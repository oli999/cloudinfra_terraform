# s3_backup.tf

# 1. Terraform: 백업 전용 S3 버킷 생성, 암호화, 오래된 백업 자동 삭제(Lifecycle), DB 서버 전용 최소 권한(IAM) 인프라 코드화

# 2. DB 서버 (Cron / Ansible): 주기적 덤프(pg_dumpall) → 압축(gzip) → S3 업로드(aws s3 cp) 및 장애 시 복구

# 1단계: Terraform으로 백업 전용 S3 버킷 및 수명 주기 구축
# DB 백업 파일에는 민감한 데이터가 포함되므로 암호화와 버전 관리를 켜고, 비용이 무한정 늘어나지 않도록 수명 주기(Lifecycle) 정책으로 30일이 지난 백업은 자동 삭제되도록 구성합니다.


resource "random_id" "backup_suffix" {
  byte_length = 4
}

# 1. DB 백업 전용 S3 버킷
resource "aws_s3_bucket" "db_backup" {
  bucket        = "pg-backup-${random_id.backup_suffix.hex}"
  force_destroy = true # 실습 종료 시 terraform destroy로 한 번에 삭제 허용
}

# 2. 서버 측 기본 암호화 (SSE-S3)
resource "aws_s3_bucket_server_side_encryption_configuration" "db_backup_enc" {
  bucket = aws_s3_bucket.db_backup.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# 3. 버전 관리 활성화 (실수로 동일 파일명 덮어쓰기 시 이전 파일 보호)
resource "aws_s3_bucket_versioning" "db_backup_ver" {
  bucket = aws_s3_bucket.db_backup.id

  versioning_configuration {
    status = "Enabled"
  }
}

# 4. 수명 주기 정책 (30일 경과한 백업 파일 자동 삭제)
resource "aws_s3_bucket_lifecycle_configuration" "db_backup_lifecycle" {
  bucket = aws_s3_bucket.db_backup.id

  rule {
    id     = "expire-old-backups"
    status = "Enabled"

    filter {} # 버킷 전체 객체에 적용

    expiration {
      days = 30
    }
  }
}