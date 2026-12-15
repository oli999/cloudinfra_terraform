
## 1. cloudflared 설치 

```bash

# 1. 최신 cloudflared RPM 패키지 다운로드
curl -L -O https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-x86_64.rpm

# 2. 패키지 설치 (관리자 권한 필요)
sudo rpm -ivh cloudflared-linux-x86_64.rpm

# 3. 설치 정상 확인 (버전이 출력되면 성공!)
cloudflared --version

```

## 2. 