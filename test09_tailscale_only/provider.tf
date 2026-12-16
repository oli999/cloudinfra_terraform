# provider.tf

# 협업시 버전 차이로 인한 오류를 방지하기 위해서 버전을 고정하는 역활
terraform {
  required_version = "~>1.17.0" # 1.17.x 버전대만 허용, 1.18.0 이상은 차단 
  required_providers {
    # 사용할 외부 플러그인(provider) 목록과 버전 정의
    aws = {
        source = "hashicorp/aws"
        version = "~> 6.0"
    }
    # tailscale provider 추가
    tailscale = {
        source = "tailscale/tailscale"
        version = "0.17.2"
    }
  }
}

# tailscale 접속정보를 변수에 있는 값을 이용해서 넣어준다.
provider "tailscale" {
  api_key = var.tailscale_api_key
  tailnet = var.tailnet_name
}

# 변수에 미리 준비된 var.tailscale_auth_key 를 사용해도 되지만 임시로 1시간짜리 키를 만들어서 사용할수도 있다.
# tailscale auth 키 생성
resource "tailscale_tailnet_key" "ec2_join_key" {
  reusable = true
  ephemeral = false
  preauthorized = true
  expiry = 3600
}

# provider 설정
# 실제 인프라를 생성할 클라우드 플렛폼과 대상 리전을 지정
provider "aws"{
    region = "ap-northeast-2" # 아시아 태평양(서울) 리전 
}