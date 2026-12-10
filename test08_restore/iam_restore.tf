# iam_backup.tf

# VMware 등 외부(On-Premise)의 Rocky Linux 서버에서 S3에 접근하려면 전용 IAM 사용자와 액세스 키가 필요합니다.
#  (만약 DB 서버가 AWS EC2라면 IAM User 대신 EC2 Instance Profile/Role을 연결합니다.)

# 보안상 핵심은 백업 업로드(PutObject)와 복구 조회(GetObject, ListBucket)만 허용하고,
#  삭제(DeleteObject) 권한은 주지 않는 것입니다. 
#  이렇게 하면 DB 서버가 해킹당하더라도 공격자가 S3에 저장된 기존 백업 파일까지 지우는 것을 막을 수 있습니다.

resource "aws_iam_user" "pg_backup_user" {
  name = "pg-s3-backup-agent2"
}

resource "aws_iam_user_policy" "pg_backup_policy" {
  name = "pg-s3-backup-policy2"
  user = aws_iam_user.pg_backup_user.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = aws_s3_bucket.db_backup.arn
      },
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"] # DeleteObject는 의도적으로 제외
        Resource = "${aws_s3_bucket.db_backup.arn}/*"
      }
    ]
  })
}


# ansible playbook 에서 필요한 값
resource "aws_iam_access_key" "pg_backup_key" {
  user = aws_iam_user.pg_backup_user.name
}

# ansible playbook 에서 필요한 값
output "backup_bucket_name" {
  value = aws_s3_bucket.db_backup.id
}

# ansible playbook 에서 필요한 값
output "backup_iam_access_key" {
  value = aws_iam_access_key.pg_backup_key.id
}

# ansible playbook 에서 필요한 값
output "backup_iam_secret_key" {
  value     = aws_iam_access_key.pg_backup_key.secret
  sensitive = true
}


resource "terraform_data" "setup_aws_cli" {
  
  triggers_replace = [
    aws_iam_access_key.pg_backup_key.id
  ]  

  provisioner "local-exec" {
    command = "ansible-playbook awscli_setup.yml"
    environment = {
      TF_AWS_ACCESS_KEY = aws_iam_access_key.pg_backup_key.id
      TF_AWS_SECRET_KEY = aws_iam_access_key.pg_backup_key.secret
      TF_AWS_REGION     = "ap-northeast-2"
      TF_S3_BUCKET      = aws_s3_bucket.db_backup.id
      TF_TELEGRAM_TOKEN = var.telegram_token
      TF_TELEGRAM_CHAT_ID = var.telegram_chat_id      
    }
  }
  provisioner "local-exec" {
    when = destroy
    command = "ansible-playbook awscli_remove.yml"
  }
}

# terraform.tfvars 에 선언한 변수의 이름과 동일한 variable 의 이름을 만들어야 기본값으로 설정된다.
variable "telegram_token" {
  type = string
  sensitive = true # 민감한 정보는 노출이 되지 않도록 설정
}

variable "telegram_chat_id" {
  type = string
}