# variables.tf

# 변수정의
variable "host_name" { 
    type = string
    default = "db-server" 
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