
## s3 에서 tfstate 를 관리해 보자

### terraform {} 블럭에 아래의 backend 설정을 추가한다 
```bash
# terraform 의 상태관리를 위한 remote 백엔드 설정
backend "s3"{
    # test07_tfstate_s3 에서 만들었던 버킷의 아이디를 적는다. 
    bucket = "ktcloud-tfstate-32807836"
    # 버킷의 하위폴더 hello 를 만들고 그안에 terraform.tfstate 가 만들어 지도록 설정
    key = "hello/terraform.tfstate"
    region = "ap-northeast-2"
    # tfstate 에는 민감한 정보가 있을수 있기 때문에 암호화
    encrypt = true
    # apply or destroy 가 진행중에 있을때는 lock 을 걸어두는 설정 (동기화 문제 해결)
    use_lockfile = true
}
```
### terraform apply 결과 

<img src="./images/image01.png">

### 동기화 lock 

<img src="./images/image02.png">


## tfstate migrate S3 원격 백엔드 → Local로 전환하기

```bash
# 1. backend "s3" 블록 주석 처리 또는 삭제main.tf(또는 backend.tf)의 terraform 블록 안에 있는 backend "s3" 설정을 주석 처리하거나 삭제합니다.
# 2. migrate
terraform init -migrate-state
# 3. terraform.tfstate 파일 확인
cat terraform.tfstate
# 4. 상태 목록 확인
terraform state list
```

## tfstate Local → S3 원격 백엔드로 전환하기

```bash
# 1. backend "s3" 블록 추가

# 2. S3로 상태 파일 업로드(-migrate-state)
terraform init -migrate-state

# 3. local 에 terraform.tfstate 파일이 비워 졌는지 확인
terraform state list
```