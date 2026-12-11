# main.tf

# 2. VPC 및 네트워크 생성 (인프라의 기초 공사)
resource "aws_vpc" "main" {
    cidr_block           = "10.0.0.0/16"
    enable_dns_hostnames = true
    tags                 = { Name = "lecture-vpc" }
}

# 인터넷 게이트웨이
resource "aws_internet_gateway" "igw" {
    vpc_id  = aws_vpc.main.id
    tags    = { Name = "lecture-igw"}
}

# 가용 영역 데이터 가져오기
data "aws_availability_zones" "available"{
    state = "available"
}

# Public Subnet (NAT Instance ec2가 위치할 곳)
resource "aws_subnet" "public_subnet" {
    vpc_id                  = aws_vpc.main.id
    cidr_block              = "10.0.1.0/24" 
    availability_zone       = data.aws_availability_zones.available.names[0]
    map_public_ip_on_launch = true 
    tags = { Name = "lecture-public-subnet" }
}

# Public 라우팅 테이블
resource "aws_route_table" "public_rt" {
    vpc_id = aws_vpc.main.id
    # vpc 대역이 아닌 다른 모든 ip 에 대한 요청은 internet gateway 로 보내겠다는 의미 
    route {
        cidr_block = "0.0.0.0/0"
        gateway_id = aws_internet_gateway.igw.id
    }
}
# public subnet 을 public_rt 로 연결 
resource  "aws_route_table_association" "public_a" {
    # public subnet 을 
    subnet_id      = aws_subnet.public_subnet.id 
    # 여기 정의된 routing table 로 연결을 하겠다는 의미 
    route_table_id = aws_route_table.public_rt.id 
}

# NAT Instance용 보안 그룹
resource "aws_security_group" "nat_sg" {
  name   = "nat-instance-sg"
  vpc_id = aws_vpc.main.id

  # 외부 SSH (운영시는 제한 권장)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  # [핵심 추가] Private Subnet(또는 VPC 전체)에서 NAT로 들어오는 트래픽 전면 허용!
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1" # 모든 프로토콜
    cidr_blocks = [aws_vpc.main.cidr_block] # 10.0.0.0/16 대역 허용
  }
  # Private Subnet에서 나가는 임의 트래픽
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# 2-2. NAT Instance(user_data로 NAT 세팅)
resource "aws_instance" "nat_ec2" {
    ami                    = data.aws_ami.latest_al2023.id
    instance_type          = "t3.micro"
    subnet_id              = aws_subnet.public_subnet.id
    # 외부로 나가야 하기 때문에 public ipv4 주소 필요 
    associate_public_ip_address = true
    vpc_security_group_ids = [aws_security_group.nat_sg.id]
    key_name               = aws_key_pair.kp.key_name
    # 다른 ec2 에서 받은 트레픽을 외부를 전달해야 하기 때문에 
    source_dest_check      = false    # NAT 인스턴스 필수!

    # 부팅 시 NAT 설정 (masquerade 및 routing)
    user_data = <<-EOF
        #!/bin/bash
        set -eux
        # 1. IP 포워딩 활성화
        echo "net.ipv4.ip_forward = 1" > /etc/sysctl.d/99-nat.conf
        sysctl -p /etc/sysctl.d/99-nat.conf

        # 2. iptables 설치 및 포워딩 전면 허용 (이 부분이 핵심!)
        dnf install -y iptables iptables-services
        systemctl enable --now iptables
        
        iptables -P FORWARD ACCEPT
        iptables -I FORWARD -j ACCEPT
        
        # 3. 내부망(10.0.0.0/16) -> 인터넷 마스커레이드
        iptables -t nat -A POSTROUTING -s ${aws_vpc.main.cidr_block} -j MASQUERADE
        service iptables save
    EOF

    tags = {
        Name = "nat-instance"
    }
}

# ----------------------------------------------------
# Private Subnet 구성 (EC2가 위치할 곳)
# ----------------------------------------------------
resource "aws_subnet" "private_subnet" {
    vpc_id                  = aws_vpc.main.id
    cidr_block              = "10.0.2.0/24" 
    availability_zone       = data.aws_availability_zones.available.names[0]
    map_public_ip_on_launch = false # Public IP 할당 안 함
    tags = { Name = "lecture-private-subnet" }
}

# Private 라우팅 테이블
resource "aws_route_table" "private_rt" {
    vpc_id = aws_vpc.main.id
    
    # 외부(인터넷)로 나가는 모든 트래픽을 NAT Instance 로 전송하도록 설정 
    route {
        cidr_block     = "0.0.0.0/0"
        # 위에서 만든 NAT Instance 로 나가도록 설정 
        network_interface_id = aws_instance.nat_ec2.primary_network_interface_id
    }
    
}

# private subnet 과  private routing table 을 연결 
resource "aws_route_table_association" "private_a" {
    subnet_id      = aws_subnet.private_subnet.id
    route_table_id = aws_route_table.private_rt.id
}

# ----------------------------------------------------
# Tailscale 온프레미스 연동 라우팅 (Public & Private 모두 적용)
# ----------------------------------------------------
# Public Subnet에서 172.16.8.0/24로 갈 때 대장 EC2를 거치도록 설정 (my_ec2 는 아래에 정의할 예정)

# aws_route 는 미리 만들어놓은 aws_route_table 에 라우팅 정보를 추가하는 용도로 사용할수 있다.
resource "aws_route" "to_onpremise_public" {
  route_table_id         = aws_route_table.public_rt.id
  destination_cidr_block = "172.16.8.0/24"
  network_interface_id   = aws_instance.my_ec2.primary_network_interface_id
}

# Private Subnet에서 172.16.8.0/24로 갈 때 대장 EC2를 거치도록 설정
resource "aws_route" "to_onpremise_private" {
  route_table_id         = aws_route_table.private_rt.id
  destination_cidr_block = "172.16.8.0/24"
  network_interface_id   = aws_instance.my_ec2.primary_network_interface_id
}

# 3. 보안 및 키 설정
resource "tls_private_key" "pk" {
    algorithm = "RSA"
    rsa_bits  = 4096
}

resource "aws_key_pair" "kp" {
    key_name   = "lecture-key"
    public_key = tls_private_key.pk.public_key_openssh
}

resource "local_file" "ssh_key" {
    filename        = "${path.module}/lecture-key.pem"
    content         = tls_private_key.pk.private_key_pem
    file_permission = "0600" 
}

resource "aws_security_group" "ssh_sg" {
    name   = "allow-ssh"
    vpc_id = aws_vpc.main.id

    ingress {
        from_port   = 22 
        to_port     = 22 
        protocol    = "tcp" 
        cidr_blocks = ["0.0.0.0/0"] 
    }
    ingress {
        from_port   = 5432 
        to_port     = 5432 
        protocol    = "tcp" 
        cidr_blocks = ["0.0.0.0/0"] 
    }
    egress {
        from_port   = 0  
        to_port     = 0  
        protocol    = "-1"  
        cidr_blocks = ["0.0.0.0/0"]
    }
}

#  EC2 인스턴스 검색
data "aws_ami" "latest_al2023" {
    most_recent   = true
    owners        = ["amazon"]
    filter {
        name   = "name"
        values = ["al2023-ami-*-x86_64"] 
    }
}

resource "aws_instance" "my_ec2" {
    ami                     = data.aws_ami.latest_al2023.id 
    instance_type           = "t3.micro" 
    
    # [수정] EC2를 Private Subnet에 배치
    subnet_id               = aws_subnet.private_subnet.id       
    
    vpc_security_group_ids  = [aws_security_group.ssh_sg.id] 
    key_name                = aws_key_pair.kp.key_name 
    # 중요한 설정  
    source_dest_check       = false  
    
    # 대장 ec2 가 만들어지는 시점에 tailscale 에 접속해서 vpn 연결을 활성화 하는작업을 script 구현하겠다
    user_data = <<-EOF
        #!/bin/bash
        # 로그 파일 생성 및 모든 출력 기록
        exec > >(tee -a /var/log/user_data_final.log) 2>&1

        # 1. 호스트네임 및 시스템 기본 설정
        hostnamectl set-hostname "${var.host_name}"
        echo "127.0.0.1 ${var.host_name}" >> /etc/hosts

        # 2. 인터넷 대기 (Private Subnet이므로 NAT 준비 대기)
        until ping -c 1 8.8.8.8 &> /dev/null; do
            sleep 5
        done        

        # 3. Tailscale 설치 및 IP 포워딩 활성화
        curl -fsSL https://tailscale.com/install.sh | sh
        systemctl enable --now tailscaled
        
        # 4. IP Forwarding 활성화
        cat <<EOT > /etc/sysctl.d/99-tailscale.conf
        net.ipv4.ip_forward = 1
        net.ipv6.conf.all.forwarding = 1
        EOT
        sysctl -p /etc/sysctl.d/99-tailscale.conf 

        # 5. Tailscale 가입 (생성된 Auth Key 사용)
        # --advertise-routes만 던져두면, 승인은 테라폼이 밖에서 해줍니다.
        # var.tailscale_auth_key 를 tailscale_tailnet_key.ec2_join_key.key 대신에 써도 된다.
        tailscale up --authkey=${tailscale_tailnet_key.ec2_join_key.key} \
                     --advertise-routes=${aws_vpc.main.cidr_block} \
                     --accept-routes    
    EOF
    
    tags = {
        Name = "my-ec2"
    }
}

# 테라폼이 기기를 찾고 라우팅을 승인하는 부분
data "tailscale_device" "my_ec2_device" {
  # db-server 호스트를  tailscale 에서 승인하도록 체크 
  hostname   = var.host_name
  wait_for   = "180s" # 약간의 시간이 걸릴수 있으니 기기가 리스트에 뜰 때까지 테라폼이 기다려줍니다.
  depends_on = [aws_instance.my_ec2]
}

# vpc 로 가는 길 뚤어주기 
resource "tailscale_device_subnet_routes" "approve_vpc_routes" {
  device_id = data.tailscale_device.my_ec2_device.id
  routes    = [aws_vpc.main.cidr_block]
}


# Public IP 출력 제거 및 Private IP만 유지
output "instance_private_ip"{
    description = "만들어진 ec2 의 private ipv4 주소"
    value = aws_instance.my_ec2.private_ip
}

resource "local_file" "ansible_inventory"{
    filename = "${path.module}/inventory.yml"
    content = yamlencode({
        all = {
            hosts = {
                # [수정] 인벤토리에 EC2의 Private IP 기록
                "${aws_instance.my_ec2.private_ip}" = {
                    ansible_user = "ec2-user"
                    ansible_ssh_private_key_file = "${path.module}/lecture-key.pem"
                }
            }
        }
    })
}

resource "local_file" "ansible_config"{
    filename = "${path.module}/ansible.cfg"
    content = <<-EOF
        [defaults]
        inventory = ./inventory.yml
        host_key_checking = False
    EOF
}

resource "terraform_data" "wait_for_instance"{
    depends_on = [aws_instance.my_ec2, local_file.ansible_inventory, local_file.ansible_config]
    triggers_replace = aws_instance.my_ec2.id

    provisioner "local-exec" {
        # user_data에서 Tailscale 세팅이 완벽히 끝날 때까지  대기 240초
        # Tailscale 경로가 PC까지 갱신되어야 Ansible이 Private IP로 접근 가능합니다.
        command = "sleep 240"
    }
}

resource "terraform_data" "ansible_run"{
    depends_on = [ terraform_data.wait_for_instance ]
    triggers_replace = {
        instance_id = aws_instance.my_ec2.id
        always_run  = "${timestamp()}" 
    }
    provisioner "local-exec" {
      command = "ANSIBLE_SSH_PIPELINING=1 ansible-playbook site.yml"
      #command = "echo 'tailscale success!' "
    }
}

