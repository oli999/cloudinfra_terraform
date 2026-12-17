# main.tf

terraform {
  required_version = "~> 1.17.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-northeast-2"
}

resource "aws_dynamodb_table" "members"{
    # table 의 이름을 짓는 느낌으로 이름을 정한다
    name ="members"
    # 요청의 갯수당 과금 하겠다는 의미 (비용 미미함)
    billing_mode = "PAY_PER_REQUEST"
    # partition key (RDBMS 의 PK 와 유사)
    hash_key = "num"
    # 속성을 이용해서 
    attribute{
      name = "num" # num 의 type 을 설정한다 
      type = "N" # N 은 숫자, S 는 문자 , L 은 목록, M 은 Map(dict)
    }

    tags = {
      Name = "members TABLE"
    }
}