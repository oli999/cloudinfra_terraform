# backend/main.py

import boto3
from boto3.dynamodb.conditions import Attr
from botocore.exceptions import ClientError

# 1. DynamoDB 리소스 및 'members' 테이블 객체 연결
# (로컬 ~/.aws/credentials 또는 환경변수의 AWS 자격증명 자동 사용)
dynamodb = boto3.resource("dynamodb", region_name="ap-northeast-2")
# terraform 으로 미리 만들어 두었던 테이블을 사용할 준비
table = dynamodb.Table("members")

# [Create] 회원 등록 (중복 num 덮어쓰기 방지 조건 추가)
def add_member(member: dict):
    try:
        table.put_item(
            Item=member,
            # 이미 같은 num(PK)이 존재하면 덮어쓰지 않고 에러 발생 (RDBMS의 PK 중복 방지와 동일)
            ConditionExpression="attribute_not_exists(num)",
        )
        print(f"[등록 완료] {member['num']}번 - {member['name']}")
    except ClientError as e:
        if e.response["Error"]["Code"] == "ConditionalCheckFailedException":
            print(f"[등록 실패] {member['num']}번 회원은 이미 존재합니다.")
        else:
            raise


# [Read] 회원 번호(PK)로 단건 조회 - 가장 빠르고 저렴한 방식
def get_member(num: int):
    res = table.get_item(Key={"num": num})
    item = res.get("Item")
    if not item:
        print(f"[조회 실패] {num}번 회원을 찾을 수 없습니다.")
        return None
    print(f"[단건 조회] {item}")
    return item


# [Update] 회원 정보 수정 (기존에 없던 속성도 자유롭게 추가 가능)
def update_member_addr(num: int, new_addr: str, is_vip: bool = False):
    res = table.update_item(
        Key={"num": num},
        # 주의: 'name', 'status' 등은 DynamoDB 예약어이므로 Expression에서 쓸 때는 #n 별칭 필요
        UpdateExpression="SET addr = :a, vip = :v",
        ExpressionAttributeValues={
            ":a": new_addr,
            ":v": is_vip,
        },
        ReturnValues="ALL_NEW",  # 수정 완료 후의 최신 아이템 반환
    )
    print(f"[수정 완료] {res['Attributes']}")


# [Read] 전체 회원 목록 조회 및 조건 필터링
def list_members(city: str | None = None):
    if city:
        # FilterExpression: 테이블을 모두 읽은 뒤 조건에 맞는 결과만 반환
        res = table.scan(FilterExpression=Attr("addr").eq(city))
    else:
        res = table.scan()

    items = res.get("Items", [])
    print(f"\n[목록 조회 결과 - 총 {len(items)}명]")
    # DynamoDB는 기본 정렬을 보장하지 않으므로 화면 출력 시 num 기준 정렬
    for item in sorted(items, key=lambda x: int(x["num"])):
        print(f" - {item}")


# [Delete] 회원 삭제
def delete_member(num: int):
    table.delete_item(Key={"num": num})
    print(f"[삭제 완료] {num}번 회원 삭제됨")


# main 으로 실행되었을때 실행되는 코드 블럭 
# 실행방법:  python3.12  main.py
if __name__ == "__main__":

    print("=== 1. Schemaless 회원 등록 테스트 ===")
    # 회원마다 속성의 종류와 구조(리스트, 중첩 딕셔너리 등)가 달라도 정상 저장됨
    add_member({"num": 1, "name": "김철수", "addr": "서울"})
    add_member({"num": 2, "name": "이영희", "addr": "인천", "skills": ["Python", "Docker"]})
    add_member({
        "num": 3,
        "name": "박민수",
        "addr": "서울",
        "profile": {"role": "DevOps", "career_years": 3},
    })

    # 동일 PK(1번) 중복 등록 차단 테스트
    add_member({"num": 1, "name": "중복유저", "addr": "대전"})

    print("\n=== 2. 단건 조회 & 수정 테스트 ===")
    get_member(2)
    update_member_addr(num=1, new_addr="판교", is_vip=True)

    print("\n=== 3. 전체 조회 & 필터 조회 테스트 ===")
    list_members()
    list_members(city="서울")

    print("\n=== 4. 삭제 후 최종 확인 ===")
    delete_member(2)
    list_members()