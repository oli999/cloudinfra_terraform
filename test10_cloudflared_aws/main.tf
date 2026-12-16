# main.tf

# 전체 아키텍처 흐름:
# 1. VPC 및 Public / Private 서브넷 구성
# 2. Public 서브넷에 NAT Instance 배치 (Private 서브넷의 인터넷 아웃바운드 출구)
# 3. Private 서브넷에 대장 EC2(Tailscale Subnet Router) 배치 및 VPN 자동 가입
# 4. AWS VPC 라우팅 테이블 + Tailscale 라우팅 승인을 통한 온프레미스(172.16.8.0/24) 양방향 연동
# 5. Cloudflare Tunnel / DNS / Ingress 라우팅 규칙 생성 (http://localhost:80)
# 6. ansible.cfg 및 inventory.ini 자동 생성 후 Tailscale 사설망(Private IP)으로 플레이북 실행

# ==============================================================================
# 1. VPC 및 Public 네트워크 구성 (인프라의 기초 공사)
# ==============================================================================

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "lecture-vpc" }
}

# 인터넷 게이트웨이(IGW): VPC와 외부 공용 인터넷을 연결하는 관문
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "lecture-igw" }
}

# 가용 영역 데이터 가져오기
data "aws_availability_zones" "available" {
  state = "available"
}

# Public Subnet (NAT Instance ec2가 위치할 곳)
resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "lecture-public-subnet" }
}

# Public 라우팅 테이블
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id

  # VPC 내부 대역(10.0.0.0/16)을 제외한 모든 외부 트래픽(0.0.0.0/0)은 IGW로 전달
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

# Public 서브넷과 Public 라우팅 테이블 연결
resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

# ==============================================================================
# 2. NAT Instance 구성 (비용 절감을 위해 NAT Gateway 대신 EC2로 직접 구현)
# ==============================================================================

resource "aws_security_group" "nat_sg" {
  name   = "nat-instance-sg"
  vpc_id = aws_vpc.main.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Private Subnet(또는 VPC 전체)에서 NAT로 들어오는 트래픽 전면 허용
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "nat_ec2" {
  ami                         = data.aws_ami.latest_al2023.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.public_subnet.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.nat_sg.id]
  key_name                    = aws_key_pair.kp.key_name
  source_dest_check           = false # NAT 인스턴스 필수 설정

  user_data = <<-EOF
    #!/bin/bash
    set -eux
    # 1. IP 포워딩 활성화
    echo "net.ipv4.ip_forward = 1" > /etc/sysctl.d/99-nat.conf
    sysctl -p /etc/sysctl.d/99-nat.conf

    # 2. iptables 설치 및 포워딩 전면 허용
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

# ==============================================================================
# 3. Private 네트워크 구성 (외부에서 직접 접근 불가한 보안 영역)
# ==============================================================================

resource "aws_subnet" "private_subnet" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false
  tags                    = { Name = "lecture-private-subnet" }
}

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block           = "0.0.0.0/0"
    network_interface_id = aws_instance.nat_ec2.primary_network_interface_id
  }
}

resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_subnet.id
  route_table_id = aws_route_table.private_rt.id
}

# ==============================================================================
# 4. Tailscale 온프레미스 연동 라우팅 (AWS VPC -> 온프레미스 172.16.8.0/24 방향)
# ==============================================================================

resource "aws_route" "to_onpremise_public" {
  route_table_id         = aws_route_table.public_rt.id
  destination_cidr_block = "172.16.8.0/24"
  network_interface_id   = aws_instance.my_ec2.primary_network_interface_id
}

resource "aws_route" "to_onpremise_private" {
  route_table_id         = aws_route_table.private_rt.id
  destination_cidr_block = "172.16.8.0/24"
  network_interface_id   = aws_instance.my_ec2.primary_network_interface_id
}

# ==============================================================================
# 5. SSH 키 페어 자동 생성 및 EC2 보안 그룹 설정
# ==============================================================================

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

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ==============================================================================
# 6. 최신 AMI 조회 및 Private EC2(Tailscale Subnet Router / 대장 EC2) 생성
# ==============================================================================

data "aws_ami" "latest_al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

resource "aws_instance" "my_ec2" {
  ami                    = data.aws_ami.latest_al2023.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.private_subnet.id
  vpc_security_group_ids = [aws_security_group.ssh_sg.id]
  key_name               = aws_key_pair.kp.key_name
  source_dest_check      = false

  user_data = <<-EOF
    #!/bin/bash
    exec > >(tee -a /var/log/user_data_final.log) 2>&1

    # 1. 호스트네임 및 시스템 기본 설정
    hostnamectl set-hostname "${var.host_name}"
    echo "127.0.0.1 ${var.host_name}" >> /etc/hosts

    # 2. 인터넷 대기 (Private Subnet이므로 NAT 준비 대기)
    until ping -c 1 8.8.8.8 &> /dev/null; do
        sleep 5
    done

    # 3. Tailscale 설치 및 활성화
    curl -fsSL https://tailscale.com/install.sh | sh
    systemctl enable --now tailscaled

    # 4. IP Forwarding 활성화
    cat <<EOT > /etc/sysctl.d/99-tailscale.conf
    net.ipv4.ip_forward = 1
    net.ipv6.conf.all.forwarding = 1
    EOT
    sysctl -p /etc/sysctl.d/99-tailscale.conf

    # 5. Tailscale 가입
    tailscale up --authkey=${tailscale_tailnet_key.ec2_join_key.key} \
                 --advertise-routes=${aws_vpc.main.cidr_block} \
                 --accept-routes
  EOF

  tags = {
    Name = "my-ec2"
  }
}

# ==============================================================================
# 7. Tailscale 콘솔 내 기기 탐색 및 VPC 서브넷 라우팅 자동 승인
# ==============================================================================

# 변수에 미리 준비된 var.tailscale_auth_key 를 사용해도 되지만 임시로 1시간짜리 키를 만들어서 사용할수도 있다.
# tailscale auth 키 생성
resource "tailscale_tailnet_key" "ec2_join_key" {
  reusable = true
  ephemeral = false
  preauthorized = true
  expiry = 3600
}

data "tailscale_device" "my_ec2_device" {
  hostname   = var.host_name
  wait_for   = "180s"
  depends_on = [aws_instance.my_ec2]
}

resource "terraform_data" "delete_tailscale_device" {
  input = {
    device_id = data.tailscale_device.my_ec2_device.id
    api_key   = var.tailscale_api_key
  }

  provisioner "local-exec" {
    when       = destroy
    on_failure = continue

    environment = {
      TS_API_KEY = self.input.api_key
    }

    command = "curl -sS -X DELETE -H \"Authorization: Bearer $TS_API_KEY\" https://api.tailscale.com/api/v2/device/${self.input.device_id}"
  }
}

resource "tailscale_device_subnet_routes" "approve_vpc_routes" {
  device_id  = data.tailscale_device.my_ec2_device.id
  routes     = [aws_vpc.main.cidr_block]
  depends_on = [terraform_data.delete_tailscale_device]
}

# ==============================================================================
# 8. Cloudflare Tunnel 및 DNS 설정
# ==============================================================================

# 8-1. Tunnel Secret 생성
resource "random_password" "tunnel_secret" {
  length  = 64
  special = false
}

# 8-2. Cloudflare Tunnel 본체 생성
resource "cloudflare_zero_trust_tunnel_cloudflared" "vmware_tunnel" {
  account_id = var.cloudflare_account_id
  name       = "vmware-local-tunnel"
  secret     = base64encode(random_password.tunnel_secret.result)
}

# 8-3. DNS CNAME 레코드 생성
resource "cloudflare_record" "vmware_dns" {
  zone_id = var.cloudflare_zone_id
  name    = "@"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.id}.cfargotunnel.com"
  type    = "CNAME"
  proxied = true
}

# 8-4. Tunnel 라우팅 규칙 (EC2 내부 localhost:80 서비스로 전달)
resource "cloudflare_zero_trust_tunnel_cloudflared_config" "vmware_config" {
  account_id = cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.id

  config {
    ingress_rule {
      hostname = var.domain_name
      service  = "http://localhost:80"
    }

    ingress_rule {
      service = "http_status:404"
    }
  }
}

# ==============================================================================
# 9. Ansible 환경 파일(ansible.cfg, inventory.ini) 생성 및 원격 플레이북 실행
# ==============================================================================

resource "local_file" "ansible_inventory" {
  filename = "${path.module}/inventory.ini"
  content  = <<-EOF
    [ec2]
    ${aws_instance.my_ec2.private_ip} ansible_user=ec2-user ansible_ssh_private_key_file=${path.module}/lecture-key.pem
  EOF
}

resource "local_file" "ansible_config" {
  filename = "${path.module}/ansible.cfg"
  content  = <<-EOF
    [defaults]
    inventory = ./inventory.ini
    host_key_checking = False
  EOF
}

resource "null_resource" "run_ansible_remote" {
  depends_on = [
    tailscale_device_subnet_routes.approve_vpc_routes,
    cloudflare_zero_trust_tunnel_cloudflared_config.vmware_config,
    cloudflare_record.vmware_dns,
    local_file.ssh_key,
    local_file.ansible_inventory,
    local_file.ansible_config
  ]

  triggers = {
    instance_id  = aws_instance.my_ec2.id
    tunnel_token = cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.tunnel_token
  }

  # [생성 시 실행] Tailscale 경로가 로컬 PC에 반영되도록 대기 후 원격 EC2에 cloudflared 설치
  provisioner "local-exec" {
    environment = {
      CF_TUNNEL_TOKEN = nonsensitive(cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.tunnel_token)
    }
    command = "sleep 30 && ANSIBLE_SSH_PIPELINING=1 ansible-playbook ./playbook/nginx_setup.yml ./playbook/cloudflared_setup.yml"
  }
}

# ==============================================================================
# 10. 출력값(Output)
# ==============================================================================

output "instance_private_ip" {
  description = "만들어진 ec2 의 private ipv4 주소"
  value       = aws_instance.my_ec2.private_ip
}