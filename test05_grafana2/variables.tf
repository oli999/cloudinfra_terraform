# variables.tf 파일

# 사용할 변수에 대한 정의 
variable "grafana_url" {
  type    = string
  default = "http://172.16.8.200:3000"
}

# default 값을 설정하지 않으면 terraform.tfvars 에 정의된 값이 사용된다.
variable "grafana_auth" {
  type      = string
  # 디버깅 콘솔찰에 변수의 내용이 출력되지 않게 sensitive = true 를 설정해 둔다.
  sensitive = true
}

variable "telegram_token" {
  type      = string
  sensitive = true
}

variable "telegram_chat_id" {
  type      = string
  sensitive = true
}