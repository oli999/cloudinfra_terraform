
## 다운 받은 terraform hcl 파일 사용해 보기

```bash
terraform {
  required_providers {
    # grafana provider 설정 
    grafana = {
      source  = "grafana/grafana"
      version = "~> 3.0"
    }
  }
}

# grafana 접속 url 정보와 인증 정보 명시 
provider "grafana"{
    url = "http://172.16.8.200:3000"
    auth = "admin:admin"
}
```
위의 정보만 main.tf 파일에 추가해서 실행하면 Alert Rule 이 자동으로 만들어진다 