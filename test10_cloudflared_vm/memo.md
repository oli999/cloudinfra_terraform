
## 초기화 하기

```bash
# 구동 중인 서비스 중지 및 등록 해제
sudo cloudflared service uninstall
# 설정 파일 및 인증서 영구 삭제
sudo rm -rf /etc/cloudflared/
rm -rf ~/.cloudflared/

# (선택) 기존 cloudflared 프로그램 자체를 삭제
# (Rocky Linux용)
sudo dnf remove cloudflared -y
```

## 기존에 실습한 DNS 레코드가 있으면 미리 삭제한다

<img src="./images/image01.png">

## terraform apply

```bash
tinit
tplan
taa
```

