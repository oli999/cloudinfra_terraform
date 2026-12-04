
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

<img src="./images/image.png">