# compute.tf

# 1. SSH 키 페어 생성 (TLS 라이브러리 활용)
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

# 2. 보안 그룹 (ASG용)
resource "aws_security_group" "asg_sg" {
  name   = "allow-ssh-http"
  vpc_id = aws_vpc.main.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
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

# 3. 최신 Amazon Linux 2023 AMI 조회
data "aws_ami" "latest_al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}


# 내가 만든 최신 Packer 커스텀 AMI 조회
# data "aws_ami" "custom_web" {
#   most_recent = true
#   # "self"를 쓰면 현재 로그인한 본인 계정(401007297971) 소유 AMI를 자동 조회함
#   # (각자의 AWS 계정에서 실습할 때도 계정 ID 수정 없이 그대로 동작)
#   owners      = ["self"]

#   filter {
#     name   = "name"
#     values = ["ami-web-*"]
#   }

#   filter {
#     name   = "state"
#     values = ["available"]
#   }
# }

# 4. ASG Launch Template (ec2 의 설계도) 만들기 
resource "aws_launch_template" "lt" {
    # 생성되는 ec2 이름의 접두어 정의하기
    name_prefix = "lecture-asg-"
    # ami 선택 
    image_id = data.aws_ami.latest_al2023.id

    # 우리가 만든 Custom AMI 를 사용하려면 아래의 코드를 사용한다 
    #image_id = data.aws_ami.custom_web.id

    # 인스턴스 type
    instance_type = var.instance_type  # 변수에 있는 내용을 참조
    # 생성되는 ec2 가 공통으로 사용할 보안그룹
    vpc_security_group_ids = [aws_security_group.asg_sg.id]
    # 사용할 키의 이름
    key_name = aws_key_pair.kp.key_name

    # 프로비저닝 후에 실행할 user_data (여기서는 테스트용으로 nginx 설치및 시작)
    user_data = base64encode(<<-EOF
        #!/bin/bash
        dnf update -y
        dnf install -y nginx
        systemctl enable --now nginx
        echo "<h1>Hello from ASG Instance</h1>" > /usr/share/nginx/html/index.html
    EOF
    )

    # custom AMI 을 사용할꺼면 이미 Nginx 설치 및 index.html 구성을 완료했으므로
    # 부팅 시 dnf install을 다시 실행하는 user_data는 불필요함 (ASG 확장 속도 대폭 단축)
    # 만약 부팅 시점에 페이지 내용만 덮어쓰고 싶다면 아래처럼 최소한의 명령만 남김:
    # user_data = base64encode(<<-EOF
    #   #!/bin/bash
    #   echo "<h1>Hello from ASG ($(hostname -f))</h1>" > /usr/share/nginx/html/index.html
    # EOF
    # )

    # 시작 템플릿을 통해 생성될 리소스에 대한 상태 테그 설정 
    tag_specifications {
        # 테그를 적용할 리소스의 종류
        resource_type = "instance"
        # ASG 가 인스턴스를 생성할때 마다 이 이름을 붙여준다.
        tags = { Name = "asg-instance" }
    } 

    # 기본 5분 주기 CloudWatch 지표를 1분 주기로 단축 (실습 대기 시간 감소)
    monitoring {
      enabled = true
    }
}

# 5. 위의 설계도를 이용해서 실제 동작할  Auto Scaling Group 정의
resource "aws_autoscaling_group" "asg" {
    name = "lecture-asg"
    # ec2 가 위치할 서브넷을 등록한다 
    vpc_zone_identifier = [aws_subnet.public_subnet_1.id, aws_subnet.public_subnet_2.id]
    # 이상적인(원하는) ec2 의 갯수
    desired_capacity = var.desired_capacity
    # 어떤 기준 때문에 갯수를 늘린다면 가능한 최대 갯수  
    max_size = var.max_size
    # 어떤 기준 때문에 갯수를 줄인다면 줄인후에 가동되어야 하는 최소 갯수
    min_size = var.min_size
    # 위에서 만든 template 정보를 등록한다
    launch_template {
        id = aws_launch_template.lt.id
        # 항상 최신의 이미지를 사용하도록(항상 최신의 template 을 사용하도록)
        version = "$Latest"
    }
}

# 6. ASG 에 의해 생성된 실제 인스턴스의 정보를 조회 
data "aws_instances" "asg_nodes" {
  # ASG가 먼저 생성되어야 된다 
  # ASG 생성이 완료될 때까지 이 조회를 기다리도록 순서를 강제합니다.
  depends_on = [aws_autoscaling_group.asg]

  # 필터링 조건: 수많은 인스턴스 중 어떤 인스턴스를 골라낼지 정합니다.
  instance_tags = {
    # AWS가 ASG 소속 인스턴스에 자동으로 붙여주는 "소속 태그"를 이용합니다.
    # "이 ASG 이름(lecture-asg)을 가진 그룹에 속한 애들 다 모여!" 라는 뜻입니다.
    "aws:autoscaling:groupName" = aws_autoscaling_group.asg.name
  }

  # 상태 필터: 꺼져 있거나(stopped) 생성 중인 애들은 빼고, 
  # 지금 바로 접속해서 일할 수 있는 'running' 상태인 애들만 골라내기
  instance_state_names = ["running"]
}

# 7. 조회된 인스턴스 정보 출력 

output "asg_instance_ips" {
  description = "Auto Scaling Group 인스턴스들의 Public IP"
  value       = data.aws_instances.asg_nodes.public_ips
}


# 8. CPU 사용률 기반 자동 확장 정책 (Target Tracking)
resource "aws_autoscaling_policy" "cpu_policy" {
  name                      = "lecture-cpu-target-tracking"
  autoscaling_group_name    = aws_autoscaling_group.asg.name
  policy_type               = "TargetTrackingScaling"
  estimated_instance_warmup = 60 # 기본 300초 -> 60초로 단축

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    # 빠른 실습을 위해 50% 로 잡았다
    target_value = 50.0 # 전체 인스턴스 평균 CPU가 50%를 넘으면 즉시 확장
  }
}
