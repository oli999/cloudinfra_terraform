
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

## grafana 대시보드 다운로드 및 provision

https://grafana.com/grafana/dashboards


```bash
# dashboards 라는 폴더를 만들고
mkdir -p dashboards

# 최신 버전을 다운로드 해서 dashboards/node_exporter_full.json 에 저장하기 
curl -sL https://grafana.com/api/dashboards/1860/revisions/latest/download -o dashboards/node_exporter_full.json
```

## main.tf 에 grafana_dashboard 리소스 추가

```bash
# 5. Node Exporter Full 대시보드(ID: 1860) 배포
resource "grafana_dashboard" "node_exporter" {
  # 루트(Dashboards)에 배치하려면 folder 줄을 생략하고, 폴더에 넣으려면 주석을 해제합니다.
  # folder    = grafana_folder.test_alerts.uid
  overwrite = true

  config_json = replace(
    file("${path.module}/dashboards/node_exporter_full.json"),
    "$${DS_PROMETHEUS}",
    grafana_data_source.prometheus.uid
  )
}
```


