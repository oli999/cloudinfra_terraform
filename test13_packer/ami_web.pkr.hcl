# ami_web.pkr.hcl 파일

packer {
  # Packer로 AWS 및 Ansible을 제어하기 위한 플러그인 선언
  required_plugins {
    # aws 의 인증정보가 .aws 폴더안에 설정되어 있어야 아래의 플러그인이 정상동작한다
    amazon = {
      version = ">= 1.2.8"
      source  = "github.com/hashicorp/amazon"
    }
    # ec2 인스턴스를 임시로 실행해서 ansible playbook 을 이용해서 무언가를 설치 하기 위해
    ansible = {
      version = ">= 1.1.0"
      source  = "github.com/hashicorp/ansible"
    }
  }    
}

# 우리가 만든 AMI 이미지는 AWS의 EBS 스냅샷으로 저장됨 (약간의 스토리지 비용 발생)
source "amazon-ebs" "web_image" {
  # 최신 ami 를 구별할수 있도록 뒤에 timestamp 를 찍으면 편리하다 
  ami_name      = "ami-web-{{timestamp}}"
  instance_type = "t3.micro"
  region        = "ap-northeast-2"
  ssh_username  = "ec2-user"

  # 최신 Amazon Linux 2023 공식 AMI 자동 조회
  source_ami_filter {
    filters = {
      name                = "al2023-ami-2023*-x86_64"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }
    most_recent = true
    owners      = ["amazon"]
  }

  # 빌드 중 임시로 뜨는 EC2 인스턴스 태그
  run_tags = {
    Name = "packer-builder-web"
  }

  # 최종 생성되는 AMI 및 연결된 EBS 스냅샷 태그 (실습 후 식별 및 삭제 용이)
  tags = {
    Name      = "ami-web-{{timestamp}}"
    ManagedBy = "Packer"
  }
  snapshot_tags = {
    Name      = "ami-web-snapshot-{{timestamp}}"
    ManagedBy = "Packer"
  }
}

# build 정보
build {
  sources = ["source.amazon-ebs.web_image"]

  # Ansible을 이용해서 nginx를 셋팅합니다.
  provisioner "ansible" {
    playbook_file = "./nginx_setup.yml"
    user          = "ec2-user"
    use_proxy     = false

    # /etc/ansible/ansible.cfg 설정과 무관하게 SSH 호스트 키 확인 프롬프트 방지
    ansible_env_vars = [
      "ANSIBLE_HOST_KEY_CHECKING=False"
    ]
  }
}