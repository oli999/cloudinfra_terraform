
## 우리가 만든 최신 AMI 이미지 조회

```bash
data "aws_ami" "custom_web" {
  most_recent = true
  # "self"를 쓰면 현재 로그인한 본인 계정(401007297971) 소유 AMI를 자동 조회함
  # (각자의 AWS 계정에서 실습할 때도 계정 ID 수정 없이 그대로 동작)
  owners      = ["self"]

  filter {
    name   = "name"
    # 우리가 만든 AMI 이미지의 이름 형식  ami-web-{timestamp}
    values = ["ami-web-*"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}
```

## 빌드후에 Nginx 가 실행중인지 테스트 하기

```bash
curl http://[ec2 의 ipv4 주소]
```
