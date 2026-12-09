# main.tf
# 협업시 버전 차이로 인한 오류를 방지하기 위해서 버전을 고정하는 역활
terraform {
  required_version = "~>1.17.0" # 1.17.x 버전대만 허용, 1.18.0 이상은 차단 
  required_providers {
    # 사용할 외부 플러그인(provider) 목록과 버전 정의
    aws = {
        source = "hashicorp/aws"
        version = "~> 6.0"
    }
  }
}

# provider 설정
# 실제 인프라를 생성할 클라우드 플렛폼과 대상 리전을 지정
provider "aws"{
    region = "ap-northeast-2" # 아시아 태평양(서울) 리전 
}

# 변수선언 
variable "my_message" {
  default = "Hello from Terraform + Ansible!"
}

# terraform.tfvars 파일에 있는 정보가 사용되도록 변수를 선언한다.
variable "telegram_token" {
    type = string
    # 디버깅 콘솔에 출력되지 않도록 sensitive = true 설정 
    sensitive = true
}

resource "terraform_data" "run_ansible" {
  # 변수 값이 바뀌면 Ansible을 다시 실행
  triggers_replace = [
    var.my_message
  ]

  # 1. terraform apply 시 실행
  provisioner "local-exec" {
    command = "ansible-playbook create_file.yml"

    # playbook 에 전달할 환경변수 
    environment = {
      TF_MESSAGE = var.my_message
      TELEGRAM_TOKEN = var.telegram_token
    }
  }

  # 2. terraform destroy 시 실행
  provisioner "local-exec" {
    # 이 조건을 적으면 terrform destroy 할때 아래의 명령어가 자동 실행된다.
    when    = destroy
    command = "ansible-playbook delete_file.yml"
  }
}