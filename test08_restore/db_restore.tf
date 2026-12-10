# db_restore.tf

resource "terraform_data" "setup_aws_cli" {
  
  triggers_replace = [
    aws_iam_access_key.pg_backup_key.id
  ]  

  provisioner "local-exec" {
    command = "ansible-playbook postgre_setup.yml awscli_setup.yml postgre_s3_restore.yml"
    environment = {
      TF_AWS_ACCESS_KEY = aws_iam_access_key.pg_backup_key.id
      TF_AWS_SECRET_KEY = aws_iam_access_key.pg_backup_key.secret
      TF_AWS_REGION     = "ap-northeast-2"
      TF_S3_BUCKET      = aws_s3_bucket.db_backup.id  
    }
  }
  provisioner "local-exec" {
    when = destroy
    command = "ansible-playbook awscli_remove.yml postgre_remove.yml"
  }
}