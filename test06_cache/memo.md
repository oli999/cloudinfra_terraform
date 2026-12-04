

## 중앙 캐시 설정 및 적용 절차

```bash
# 삭제될 목록 디렉토리확인 (Dry-run)
find . -name ".terraform" -type d

# .terraform 숨김 폴더 찾아서 모두 삭제
find . -name ".terraform" -type d -exec rm -rf {} +

# 중앙 플러그인 캐시 디렉터리 생성
mkdir -p ~/.terraform.d/plugin-cache

# Terraform CLI 설정 파일(~/.terraformrc)에 캐시 경로 등록
cat << EOF > ~/.terraformrc
plugin_cache_dir = "$HOME/.terraform.d/plugin-cache"
EOF

# 예제 폴더에서 terraform init 실행 및 심볼릭 링크 연결 확인
terraform init
find .terraform -type l -ls

```


이 명령어는 현재 폴더 아래의 모든 .terraform 디렉터리를 찾아, {} 자리에 찾은 경로들을 한꺼번에 모아서(+) rm -rf 명령 한 번으로 일괄 삭제하는 구문입니다.

1. 명령어 구성 요소별 역할
find .: 현재 디렉터리(.)를 기준으로 모든 하위 폴더를 재귀적으로 탐색합니다.

-name ".terraform": 이름이 정확히 .terraform인 항목만 걸러냅니다.

-type d: 일반 파일은 제외하고 디렉터리(d)만 대상으로 지정합니다.

-exec rm -rf: 조건에 맞는 대상을 찾았을 때 rm -rf(하위 포함 강제 삭제) 명령을 실행합니다.

{} (치환 자리표시자): find가 찾아낸 디렉터리 경로들이 실제로 대입되는 위치입니다.

+ (일괄 실행 종료자): -exec 옵션의 끝을 알리며, 찾은 경로들을 개별 실행하지 않고 하나의 명령줄 인자로 묶어서 전달합니다.

2. 핵심 포인트: {} 와 +의 동작 방식 (+ vs \;)
-exec를 닫을 때는 끝에 \; 또는 +를 사용하는데, 두 기호는 프로세스 호출 방식에서 큰 차이가 있습니다. 만약 하위 폴더에서 .terraform 디렉터리 3개를 찾았다면 내부적으로 다음과 같이 실행됩니다.