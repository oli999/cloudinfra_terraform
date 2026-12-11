# iam_backup.tf


# 이미 존재하는 S3 버킷 조회 (새로 생성하지 않음)
data "aws_s3_bucket" "db_backup" {
  # 미리 만들어둔 변수에 있는 내용을 참조한다 
  bucket = var.backup_bucket_name
}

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
        # 참조된 data 를 사용할때는 앞에 data. 을 붙여준다.
        Resource = data.aws_s3_bucket.db_backup.arn
      },
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"] # DeleteObject는 의도적으로 제외
        Resource = "${data.aws_s3_bucket.db_backup.arn}/*"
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
  value = data.aws_s3_bucket.db_backup.id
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
    command = "ansible-playbook ./playbook/site_restore.yml"
    environment = {
      TF_AWS_ACCESS_KEY = aws_iam_access_key.pg_backup_key.id
      TF_AWS_SECRET_KEY = aws_iam_access_key.pg_backup_key.secret
      TF_AWS_REGION     = "ap-northeast-2"
      TF_S3_BUCKET      = data.aws_s3_bucket.db_backup.id 
    }
  }
  provisioner "local-exec" {
    when = destroy
    command = "ansible-playbook ./playbook/site_remove.yml"
  }
}