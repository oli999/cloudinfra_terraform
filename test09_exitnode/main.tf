# main.tf

# 전체 아키텍처 흐름:
# 1. 지정된 리전에 VPC 및 Public Subnet 구성
# 2. Public Subnet에 EC2 배치 (Direct P2P 속도 확보 및 비용 최소화)
# 3. user_data로 Tailscale 설치, IP 포워딩 활성화, --advertise-exit-node 자동 가입
# 4. Tailscale API로 Exit Node 라우팅(0.0.0.0/0, ::/0) 자동 승인 및 destroy 시 기기 삭제

# ==============================================================================
# 1. VPC 및 Public 네트워크 구성
# ==============================================================================

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "vpn-vpc" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "vpn-igw" }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "vpn-public-subnet" }
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

# ==============================================================================
# 2. SSH 키 페어 자동 생성 및 보안 그룹 설정
# ==============================================================================

resource "tls_private_key" "pk" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "kp" {
  key_name   = "vpn-key"
  public_key = tls_private_key.pk.public_key_openssh
}

resource "local_file" "ssh_key" {
  filename        = "${path.module}/vpn-key.pem"
  content         = tls_private_key.pk.private_key_pem
  file_permission = "0600"
}

resource "aws_security_group" "vpn_sg" {
  name   = "vpn-sg"
  vpc_id = aws_vpc.main.id

  # 관리자 SSH 접속 (점검용, 필요 없으면 삭제 가능)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Tailscale Direct P2P(WireGuard) 연결용 UDP 포트 (중계 서버 없이 최고 속도 유지)
  ingress {
    from_port   = 41641
    to_port     = 41641
    protocol    = "udp"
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
# 3. 최신 AMI 조회 및 VPN EC2(Exit Node) 생성
# ==============================================================================

data "aws_ami" "latest_al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

resource "aws_instance" "vpn_ec2" {
  ami                         = data.aws_ami.latest_al2023.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.public_subnet.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.vpn_sg.id]
  key_name                    = aws_key_pair.kp.key_name
  source_dest_check           = false

  user_data = <<-EOF
    #!/bin/bash
    exec > >(tee -a /var/log/user_data_vpn.log) 2>&1

    # 1. 호스트네임 설정
    hostnamectl set-hostname "${var.host_name}"
    echo "127.0.0.1 ${var.host_name}" >> /etc/hosts

    # 2. Tailscale 설치 및 활성화
    curl -fsSL https://tailscale.com/install.sh | sh
    systemctl enable --now tailscaled

    # 3. IP 포워딩(IPv4, IPv6) 활성화
    cat <<EOT > /etc/sysctl.d/99-tailscale.conf
    net.ipv4.ip_forward = 1
    net.ipv6.conf.all.forwarding = 1
    EOT
    sysctl -p /etc/sysctl.d/99-tailscale.conf

    # 4. Exit Node로 선언하며 Tailscale 자동 가입
    tailscale up --authkey=${tailscale_tailnet_key.ec2_join_key.key} \
                 --advertise-exit-node
  EOF

  tags = {
    Name = "vpn-ec2"
  }
}

# ==============================================================================
# 4. Tailscale 콘솔 내 기기 탐색, Exit Node 자동 승인, destroy 시 기기 삭제
# ==============================================================================

data "tailscale_device" "vpn_ec2_device" {
  hostname   = var.host_name
  wait_for   = "180s"
  depends_on = [aws_instance.vpn_ec2]
}

resource "terraform_data" "delete_tailscale_device" {
  input = {
    device_id = data.tailscale_device.vpn_ec2_device.id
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

# Exit Node 자동 승인 (0.0.0.0/0 및 ::/0 두 경로를 모두 승인해야 Exit Node가 활성화됨)
resource "tailscale_device_subnet_routes" "approve_exit_node" {
  device_id  = data.tailscale_device.vpn_ec2_device.id
  routes     = ["0.0.0.0/0", "::/0"]
  depends_on = [terraform_data.delete_tailscale_device]
}

# ==============================================================================
# 5. 출력값(Output)
# ==============================================================================

output "vpn_public_ip" {
  description = "VPN 서버의 공인 IP (우회 적용 후 이 IP로 외부 접속됨)"
  value       = aws_instance.vpn_ec2.public_ip
}

output "ssh_command" {
  description = "점검용 SSH 접속 명령어"
  value       = "ssh ec2-user@${aws_instance.vpn_ec2.public_ip} -i ${local_file.ssh_key.filename}"
}