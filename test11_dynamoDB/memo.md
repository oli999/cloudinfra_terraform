## 만들어진 테이블을 확인할수 있다

<img src="./images/image01.png">

## aws cli 로 dynamo db 를 체험 해 보자

```bash
# 1. [Create] 1번 회원 추가 (기본 속성: num, name, addr)
aws dynamodb put-item \
  --table-name members \
  --item '{"num": {"N": "1"}, "name": {"S": "김철수"}, "addr": {"S": "서울"}}'

# 2. [Create] 2번 회원 추가 (Schemaless 체험: addr 대신 phone, skills 리스트 속성 추가)
aws dynamodb put-item \
  --table-name members \
  --item '{
    "num": {"N": "2"},
    "name": {"S": "이영희"},
    "phone": {"S": "010-1234-5678"},
    "skills": {"L": [{"S": "Terraform"}, {"S": "AWS"}]}
  }'

# 3. [Read - 단건 조회] Partition Key(num=1)로 초고속 조회
aws dynamodb get-item \
  --table-name members \
  --key '{"num": {"N": "1"}}'

# 4. [Update] 1번 회원의 주소 변경 + 기존에 없던 grade 속성 동적 추가
aws dynamodb update-item \
  --table-name members \
  --key '{"num": {"N": "1"}}' \
  --update-expression "SET addr = :a, grade = :g" \
  --expression-attribute-values '{":a": {"S": "부산"}, ":g": {"S": "VIP"}}' \
  --return-values ALL_NEW

# 5. [Read - 전체 조회] 테이블 내 모든 회원 확인 (실무에서는 대용량 테이블 Scan 지양)
aws dynamodb scan --table-name members

# 6. [Delete] 2번 회원 삭제
aws dynamodb delete-item \
  --table-name members \
  --key '{"num": {"N": "2"}}'

# 1 번회원 삭제
aws dynamodb delete-item \
  --table-name members \
  --key '{"num": {"N": "1"}}'
```

## dynamo db 를 python 으로 사용해 보자 

```bash
# 작업폴더로 이동해서 
cd backend

# ansible 을 설치할때 python3.12 가 설치되었는데 해당 python 을 이용해서 가상환경을 만들고 실행해 보자

# 준비: expat 페키지를 업데이트를 먼저 해야 한다. (1 번만 하면 됨)
sudo dnf update -y expat
# 가상환경을 만들 준비
python3.12 -m venv venv
# 가상환경 활성화
source venv/bin/activate
# python 에서 aws 에 접속하기 위한 페키지 boto3 설치 (python 버전이 낮으면 동작 안함)
pip install boto3

# python 파일 실행해서 결과를 콘솔에서 확인해 보기
python3.12 main.py

```