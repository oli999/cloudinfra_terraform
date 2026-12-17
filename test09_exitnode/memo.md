
## exit-node 확인

<img src="./images/image01.png">

## phone 이나 tablet app 에서 tailscale app 실행

<img src="./images/image02.png">

## 1. 클라이언트(PC·스마트폰)에서 우회 적용
- **앱 사용 시:** Tailscale 앱의 **Exit Node** 메뉴에서 `tokyo-vpn`을 선택하면 별도의 콘솔 승인 없이 즉시 일본 IP로 우회됩니다.

- **리눅스 CLI 사용 시:**
  - 우회 켜기:
    ```bash
    # sudo tailscale set --exit-node=exit-node
    # vmware 에 ssh 접속을 유지하려면 아래의 명령어를 이용한다 
    sudo tailscale set --exit-node=exit-node --exit-node-allow-lan-access=true
    ```
  - 우회 해제:
    ```bash
    sudo tailscale set --exit-node=
    ```
## 2. 우회 확인 및 정리
- **IP 우회 확인:** 아래 명령어 실행 결과가 Terraform 출력값인 `vpn_public_ip`와 일치하면 정상적으로 우회된 것입니다.
  ```bash
  curl ifconfig.me
  ```
- **리소스 정리:** 사용이 끝나면 아래 명령어로 도쿄 EC2와 Tailscale 콘솔에 등록된 기기를 한 번에 삭제합니다.
  ```bash
  terraform destroy -auto-approve
  ```

> **다른 리전으로 변경하기**  
> 미국 등 다른 리전으로 바꾸고 싶다면 `provider.tf`의 `region`만 `us-west-2`(오레곤) 등으로 변경하고, `host_name`만 구분해 주면 바로 재사용할 수 있습니다.