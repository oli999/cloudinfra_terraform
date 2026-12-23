# loadbalancer.tf

# Route 53 도메인 장부 정보 읽어오기
data "aws_route53_zone" "selected" {
  name = "${var.domain_name}."
  private_zone = false
}

# 미리 만들어서 준비된 인증서 가져오기 
data "aws_acm_certificate" "issued_cert" {
  domain = "*.${var.domain_name}"
  statuses = ["ISSUED"]
  most_recent = true
}

# 테스트용으로 인증서의 arn 출력해 보기
output "certificate_arn" {
  value = data.aws_acm_certificate.issued_cert.arn
}

#  HTTPS 리스너: 인증서를 달고 443 포트를 개방합니다.
resource "aws_lb_listener" "https" {
  # 아래에서 만든 ALB 의 arn 
  load_balancer_arn = aws_lb.web_alb.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-2016-08"
  
  # 여기에서는 route53.tf 를 실행하지 않고 미리 발급받은 인증서의 arn 을 사용한다
  certificate_arn = data.aws_acm_certificate.issued_cert.arn

  # 리스너가 받은 요청을 처리하는 기본 동작 설정
  default_action {
    type             = "forward"
    # 전달할 목적지의 고유 주소(ARN)
    # 위에서 정의한 Target Group(바구니)으로 손님을 보냅니다.
    # 결국 "ALB 입구 -> 리스너 -> 대상 그룹 -> 실제 EC2" 순으로 연결
    target_group_arn = aws_lb_target_group.web_tg.arn
  }
}

# 80 port 로 들어오는 요청을 443 port 로 리다일렉트 시킨다 
resource "aws_lb_listener" "web_listener" {
  load_balancer_arn = aws_lb.web_alb.arn
  port              = "80"
  protocol          = "HTTP"
  # 443 port 로 리다일렉트 이동시키는 설정
  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

# 도메인 레코드 연결: Route 53에 ALB 주소를 등록합니다.
# www.도메인 연결
resource "aws_route53_record" "www" {
  # 어느 호스팅 영역(도메인 관리소)에 기록할지 ID 지정
  # data.aws_route53_zone.selected 는 route53.tf 에 있음
  zone_id = data.aws_route53_zone.selected.zone_id
  # 실제 사용할 도메인 이름 (예: www.cloud-study.in)
  name    = "www.${var.domain_name}"
  # 레코드 타입: A 레코드 (IPv4 주소 연결)
  # 하지만 아래 alias 설정을 쓰면 단순 IP가 아닌 AWS 리소스로 직접 연결됩니다.
  type    = "A"
  #  별칭(Alias) 설정: AWS 리소스를 도메인에 직접 매핑
  alias {
    # 연결할 대상: 위에서 만든 ALB의 실제 DNS 주소
    name                   = aws_lb.web_alb.dns_name
    # ALB가 속한 지역의 고유 ID (Route 53이 내부적으로 경로를 찾을 때 사용)
    zone_id                = aws_lb.web_alb.zone_id
    # 대상의 상태 확인: ALB가 죽어있으면 DNS 응답을 하지 않도록 설정 (고가용성)
    evaluate_target_health = true
  }
}

# 루트(root) 도메인 연결
resource "aws_route53_record" "root" {
  zone_id = data.aws_route53_zone.selected.zone_id
  name    = var.domain_name
  type    = "A"
  alias {
    name                   = aws_lb.web_alb.dns_name
    zone_id                = aws_lb.web_alb.zone_id
    evaluate_target_health = true
  }
}


# 1. ALB 전용 보안 그룹 (Security Group)
# 외부 사용자가 접속할 수 있도록 80(HTTP)과 443(HTTPS) 포트 허용
resource "aws_security_group" "alb_sg" {
  name        = "lecture-alb-sg"
  description = "Allow HTTP and HTTPS traffic"
  vpc_id      = aws_vpc.main.id # ALB가 배치될 VPC ID 지정

  # 인바운드: HTTP(80) 전체 허용
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # 인바운드: HTTPS(443) 전체 허용
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # 아웃바운드: ALB가 대상 그룹(EC2) 등으로 나가는 모든 트래픽 허용
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# 2. ALB 본체 (Application Load Balancer, L7)
resource "aws_lb" "web_alb" {
  name               = "lecture-alb"
  internal           = false                            # 인터넷 경계(외부 노출용) 설정 (true면 내부망 전용)
  # application | network
  load_balancer_type = "application"                    # 로드밸런서 유형 (L7 애플리케이션 로드밸런서)
  security_groups    = [aws_security_group.alb_sg.id]   # 위에서 정의한 ALB 보안 그룹 적용

  # 고가용성을 위해 서로 다른 가용 영역(AZ)의 퍼블릭 서브넷 최소 2개 필수 지정
  subnets = [aws_subnet.public_subnet_1.id, aws_subnet.public_subnet_2.id]

  tags = {
    Name = "lecture-alb"
  }
}

# 3. 대상 그룹 (Target Group) - ALB가 받은 요청을 최종 전달할 EC2 묶음
resource "aws_lb_target_group" "web_tg" {
  name     = "lecture-tg"
  port     = 80              # 대상 EC2의 웹 서버가 수신 대기하는 포트 번호
  protocol = "HTTP"          # 대상 그룹으로 트래픽을 전달할 때 사용할 프로토콜
  vpc_id   = aws_vpc.main.id # 대상 인스턴스들이 속한 VPC ID

  # 헬스 체크: 로드밸런서가 각 EC2의 정상 작동 여부를 주기적으로 확인하는 설정
  # (수정된 값은 빠른 실습 확인을 위한 커스텀 설정이며, 생략 시 AWS 기본값이 적용됨)
  health_check {
    enabled             = true           # 헬스 체크 기능 활성화
    path                = "/"            # 상태 확인 요청을 보낼 웹 서버 경로 (루트 페이지)
    port                = "traffic-port" # 위에서 설정한 대상 그룹 포트(80)를 그대로 사용
    protocol            = "HTTP"         # 상태 확인 시 사용할 통신 규약

    # [상태 판단 기준]
    healthy_threshold   = 2 # 연속 2번 성공 시 정상(Healthy)으로 판단하여 서비스 투입
    unhealthy_threshold = 2 # 연속 2번 실패 시 비정상(Unhealthy)으로 판단하여 트래픽 차단

    # [시간 설정]
    timeout             = 3  # 응답 대기 최대 시간(초) - 초과 시 실패로 간주
    interval            = 10 # 헬스 체크 실행 주기(초) - 너무 짧으면 서버 부하 유발
  }
}

# 4. 대상 그룹 연결 (Target Group Attachment) - 생성된 EC2 인스턴스들을 대상 그룹에 등록
resource "aws_lb_target_group_attachment" "web_attach" {
  count            = var.ec2_count                     # 생성된 EC2 개수만큼 반복 등록
  target_group_arn = aws_lb_target_group.web_tg.arn    # 연결할 대상 그룹의 고유 주소(ARN)
  target_id        = aws_instance.my_ec2[count.index].id # 등록할 개별 EC2 인스턴스 ID
  port             = 80                                # 트래픽을 전달받을 EC2의 포트 번호
}

# 생성된 ALB의 접속 도메인 주소 출력
output "alb_dns_name" {
  description = "ALB 접속용 DNS 주소"
  value       = aws_lb.web_alb.dns_name
}
