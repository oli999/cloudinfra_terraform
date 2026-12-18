
## AMI 이미지를 굽기위한 packer 설치 및 설정

```bash
# rockylinux packer 설치 
sudo yum install -y yum-utils
sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/RHEL/hashicorp.repo
sudo yum -y install packer
# linux 에 기본 설치된 packer 가 아닌 우리가 설치한 packer 가 실행될수 있도록 심볼릭 링크 설정
sudo ln -sf /usr/bin/packer /usr/local/bin/packer
# 새로 만들어진 심볼릭 링크가 바로 적용될수 있도록 hash 를 리셋
hash -r
# packer 의 위치를 확인하고 
which packer
# version 도 확인해 보기 
packer --version
```

## vscode 에 packer 관련 기능을 제공하기 위한 플러그인 설치

<img src="./images/image01.png">

## packer 를 이용해서 이미지 굽기

```bash
# 아래의 동작이 잘 되기 위해서는 aws  설정이 되어 있어야한다. (인증키)
# ansible 을 사용할꺼라면 ansible 도 설치가 되어 있어야 한다 (mgmt 서버에)
# 아래의 작업은 설정만 미리 되어 있으면 github action 에서도 가능하다 

# packer 초기화
packer init ami_web.pkr.hcl
# packer 로 ami 이미지 만들어서 aws 에 등록
packer build ami_web.pkr.hcl

```
<img src="./images/image02.png">

## aws AMI 에서 구워진 이미지 확인하기 

<img src="./images/image03.png">
<img src="./images/image04.png">