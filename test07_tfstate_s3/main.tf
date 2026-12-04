# test07_tfstate_s3/main.tf 파일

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

resource "random_id" "bucket_suffix" {
    # 4 byte 크기의 렌덤한 문자열을 얻어내기 위한 설정 
    byte_length = 4
}

# s3 버킷 정의하기
resource "aws_s3_bucket" "my_bucket" {
    # s3 버킷의 이름은 전세계에서 유일해야 한다
    # 문자열을 너무 간단히 부여하면 에러가 나면서 만들어지지 않는다
    # 4 byte 크기의 random 한 16진수를 뒤에 붙여서 겹치지 않는 이름이 나오게 한다. 
    bucket = "ktcloud-tfstate-${random_id.bucket_suffix.hex}"
    # 실습의 편리를 위해 비우지 않아도 destroy 했을때 강제로 지워 질수 있도록 한다.
    force_destroy = true
}

output "bucket_id" {
    value = aws_s3_bucket.my_bucket.id
    description = "생성된 s3 버킷의 전역 고유 이름"
}

