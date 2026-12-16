# variables.tf

# tailscale 에서 필요한 변수 
variable "host_name" { 
    type = string
    default = "web-server" 
}
variable "tailnet_name"{
    type = string
}
variable "tailscale_auth_key"{
    type = string
    sensitive = true
}
variable "tailscale_api_key"{
    type = string
    sensitive = true
}

# cloudflare 에서 필요한 변수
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
