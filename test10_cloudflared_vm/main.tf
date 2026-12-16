# main.tf

terraform {
  required_providers {
    # cloudflare 를 terraform 으로 작업하기 위한 provider
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# --- Variables ----------------------------------------------------------------
variable "cloudflare_api_token" {
  description = "Cloudflare API Token"
  type        = string
  sensitive   = true
}

variable "cloudflare_zone_id" {
  description = "Cloudflare Zone ID (도메인의 고유 ID)"
  type        = string
}

variable "cloudflare_account_id" {
  description = "Cloudflare account ID"
  type        = string
}

variable "domain_name" {
  description = "연결할 외부 도메인 (예: yourdomain.com)"
  type        = string
}

# --- Provider -----------------------------------------------------------------
provider "cloudflare" {
    # 우리가 발급받은 api token 을 여기에 넣어 주어야 한다.
    api_token = var.cloudflare_api_token
}

# --- 1. Tunnel Secret 생성 (터널 인증용 무작위 암호) ------------------------
resource "random_password" "tunnel_secret" {
  length  = 64
  special = false
}

# --- 2. Cloudflare Tunnel 본체 생성 -------------------------------------------
# (참고: 계정에 기존 'vmware-local-tunnel'이 남아 있다면 삭제하거나 이름을 변경하세요)
resource "cloudflare_zero_trust_tunnel_cloudflared" "vmware_tunnel" {
  account_id = var.cloudflare_account_id
  name       = "vmware-local-tunnel"
  secret     = base64encode(random_password.tunnel_secret.result)
}

# --- 3. DNS CNAME 레코드 생성 (내 도메인 -> 클라우드플레어 터널 연결) ---------
resource "cloudflare_record" "vmware_dns" {
  # 1. Zone ID: 어떤 도메인(예: cloud-learning.site)에 레코드를 추가할지 지정합니다. (변수에서 가져옴)
  zone_id = var.cloudflare_zone_id

  # 2. 레코드 이름(Name): "@"는 서브도메인(www 등) 없이 '루트 도메인' 자체로 접속함을 의미합니다.
  name    = "@"

  # 3. 목적지(Content): 도메인으로 들어온 트래픽을 보낼 도착지입니다. 
  # 클라우드플레어가 발급한 "터널의 고유 ID.cfargotunnel.com" 주소로 동적 라우팅합니다.
  content = "${cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.id}.cfargotunnel.com"

  # 4. 레코드 타입(Type): IP 주소가 아닌 도메인 이름(cfargotunnel.com)으로 연결하므로 'CNAME'을 사용합니다.
  type    = "CNAME"

  # 5. 프록시 활성화 (proxied = true): 클라우드플레어의 핵심 기능입니다. (주황색 구름 아이콘 ON)
  # 이 옵션이 true여야 무료 SSL(HTTPS) 인증서, DDoS 공격 방어, CDN 캐싱 기능이 터널에 적용됩니다.
  proxied = true
}

# --- 4. Tunnel 라우팅 규칙 (리버스 프록시 설정) -------------------------------
# 터널로 들어온 트래픽을 사설망 어디로 보낼지 결정합니다.
resource "cloudflare_zero_trust_tunnel_cloudflared_config" "vmware_config" {
  account_id = cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.id

  config {
    # 첫 번째 규칙: 지정한 도메인으로 들어오면 VMware 내부 서비스로 전달
    ingress_rule {
      hostname = var.domain_name
      # VMware 내부 172.16.8.200 서버의 80포트(또는 8080 등 원하는 포트)로 전달
      service  = "http://172.16.8.200:80" 
    }
    # 두번째 규칙
    ingress_rule {
      hostname = "api.${var.domain_name}"
      service = "http://localhost:8000"
    }
    
    # 마지막 규칙: 매칭되는 도메인이 없으면 404 에러 반환 (필수 설정)
    ingress_rule {
      service = "http_status:404"
    }
  }
}

# --- 5. 로컬 서버에 cloudflared 설치/제거 자동화 ----------------------------
resource "null_resource" "install_cloudflared_locally" {
  
  # 1. 순서 강제: 터널 라우팅(config)과 DNS(record) 세팅이 완전히 끝난 후에만 이 블록을 실행하라!
  depends_on = [
    cloudflare_zero_trust_tunnel_cloudflared_config.vmware_config,
    cloudflare_record.vmware_dns
  ]

  triggers = {
    tunnel_token = cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.tunnel_token
  }

  # [생성 시 실행 - Rocky / RHEL 용] terraform apply 할 때 로컬에 cloudflared 설치 및 서비스 등록
  provisioner "local-exec" {
    # 2. Cloudflare 망에 세팅이 전파될 때까지 'sleep 15'로 15초를 강제로 기다려줍니다.
    command = "echo 'Cloudflare 글로벌 전파 대기 중 (15초)...' && sleep 15 && sudo cloudflared service uninstall || true ; curl -L --output cloudflared.rpm https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-x86_64.rpm && sudo dnf install -y ./cloudflared.rpm && sudo cloudflared service install ${nonsensitive(cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.tunnel_token)}"
  }

  # [삭제 시 실행 - Rocky / RHEL 용] terraform destroy 할 때 로컬의 cloudflared 서비스 중지 및 제거
  provisioner "local-exec" {
    when    = destroy
    command = "sudo cloudflared service uninstall || true && rm -f cloudflared.rpm"
  }

  # [생성 시 실행 - Ubuntu 용]
  # provisioner "local-exec" {
  #   # 2. Cloudflare 망에 세팅이 전파될 때까지 'sleep 15'로 15초를 강제로 기다려줍니다.
  #   command = "echo 'Cloudflare 글로벌 전파 대기 중 (15초)...' && sleep 15 && sudo cloudflared service uninstall || true ; curl -L --output cloudflared.deb https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb && sudo dpkg -i cloudflared.deb && sudo cloudflared service install ${nonsensitive(cloudflare_zero_trust_tunnel_cloudflared.vmware_tunnel.tunnel_token)}"
  # }

  # [삭제 시 실행 - Ubuntu 용]
  # provisioner "local-exec" {
  #   when    = destroy
  #   command = "sudo cloudflared service uninstall || true && rm -f cloudflared.deb"
  # }
}