# main.tf

terraform {
  required_providers {
    # grafana provider 설정 
    grafana = {
      source  = "grafana/grafana"
      version = "~> 3.0"
    }
  }
  # terraform 의 상태관리를 위한 remote 백엔드 설정
  backend "s3"{
    # test07_tfstate_s3 에서 만들었던 버킷의 아이디를 적는다. 
    bucket = "ktcloud-tfstate-32807836"
    # 버킷의 하위폴더 hello 를 만들고 그안에 terraform.tfstate 가 만들어 지도록 설정
    key = "grafana2/terraform.tfstate"
    region = "ap-northeast-2"
    # tfstate 에는 민감한 정보가 있을수 있기 때문에 암호화
    encrypt = true
    # apply or destroy 가 진행중에 있을때는 lock 을 걸어두는 설정 (동기화 문제 해결)
    use_lockfile = true
  }
}

# grafana 접속 url 정보와 인증 정보 명시 
provider "grafana"{
    # 미리 정의한 변수의 내용을 참조하도록 구조를 변경한다.
    url = var.grafana_url
    auth = var.grafana_auth
}

# Node Exporter Full 대시보드(ID: 1860) 배포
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

# prometheus datasource 만들기
resource "grafana_data_source" "prometheus"{
  type = "prometheus"
  name = "prometheus"
  # prometheus api 서버의 정보
  url = "http://localhost:9090"
  is_default = true
}

# 알림 규칙 전용 폴더 생성
resource "grafana_folder" "my_alerts"{
  title = "MyAlerts"
}

# contact point 설정 (Telegram contact point 를 추가하는 작업)
resource "grafana_contact_point" "telegram" {
  name = "Telegram_Alert"
  telegram {
    # 미리 정의된 변수의 내용을 참조 하도록 한다.
    token = var.telegram_token
    chat_id = var.telegram_chat_id
  }
}


resource "grafana_rule_group" "rule_group_28b39f92b2fda190" {
  org_id           = 1
  name             = "checkPer1min"
  # rule group 을 보관할 폴더의 uid 를 위에서 미리 만들어둔 정보를 참조 하도록 한다.
  folder_uid       = grafana_folder.my_alerts.uid
  interval_seconds = 60

  rule {
    name      = "CpuAlert"
    condition = "C"

    data {
      ref_id = "A"

      relative_time_range {
        from = 600
        to   = 0
      }
      # prometheus datasource 의 uid 를 참조하도록 한다.
      datasource_uid = grafana_data_source.prometheus.uid
      model          = "{\"editorMode\":\"code\",\"expr\":\"100 - (avg by(instance) (rate(node_cpu_seconds_total{mode=\\\"idle\\\"}[1m])) * 100)\",\"instant\":true,\"intervalMs\":1000,\"legendFormat\":\"__auto\",\"maxDataPoints\":43200,\"range\":false,\"refId\":\"A\"}"
    }
    data {
      ref_id     = "C"
      query_type = "expression"

      relative_time_range {
        from = 0
        to   = 0
      }

      datasource_uid = "__expr__"
      model          = "{\"conditions\":[{\"evaluator\":{\"params\":[80],\"type\":\"gt\"},\"operator\":{\"type\":\"and\"},\"query\":{\"params\":[\"C\"]},\"reducer\":{\"params\":[],\"type\":\"last\"},\"type\":\"query\"}],\"datasource\":{\"type\":\"__expr__\",\"uid\":\"__expr__\"},\"expression\":\"A\",\"intervalMs\":1000,\"maxDataPoints\":43200,\"refId\":\"C\",\"type\":\"threshold\"}"
    }

    no_data_state  = "NoData"
    exec_err_state = "Error"
    annotations = {
      summary = "Cpu 가 폭주합니다.\n조치를 취해 주세요 !"
    }
    is_paused = false

    notification_settings {
      # 위에서 미리 정의한 contact point 를 참조 하도록 한다.
      contact_point = grafana_contact_point.telegram.name
    }
  }
  rule {
    name      = "ServerDownAlert"
    condition = "C"

    data {
      ref_id = "A"

      relative_time_range {
        from = 600
        to   = 0
      }

      # prometheus datasource 의 uid 를 참조하도록 한다.
      datasource_uid = grafana_data_source.prometheus.uid
      model          = "{\"editorMode\":\"code\",\"expr\":\"up{job=\\\"node\\\", instance!=\\\"127.0.0.1:9100\\\"}\",\"instant\":true,\"intervalMs\":1000,\"legendFormat\":\"__auto\",\"maxDataPoints\":43200,\"range\":false,\"refId\":\"A\"}"
    }
    data {
      ref_id     = "C"
      query_type = "expression"

      relative_time_range {
        from = 0
        to   = 0
      }

      datasource_uid = "__expr__"
      model          = "{\"conditions\":[{\"evaluator\":{\"params\":[0],\"type\":\"eq\"},\"operator\":{\"type\":\"and\"},\"query\":{\"params\":[\"C\"]},\"reducer\":{\"params\":[],\"type\":\"last\"},\"type\":\"query\"}],\"datasource\":{\"type\":\"__expr__\",\"uid\":\"__expr__\"},\"expression\":\"A\",\"intervalMs\":1000,\"maxDataPoints\":43200,\"refId\":\"C\",\"type\":\"threshold\"}"
    }

    no_data_state  = "NoData"
    exec_err_state = "Error"
    annotations = {
      summary = "서버가 down 됬다!\n체크 요망"
    }
    is_paused = false

    notification_settings {
      # 위에서 미리 정의한 contact point 를 참조 하도록 한다.
      contact_point = grafana_contact_point.telegram.name
    }
  }
  rule {
    name      = "RootDiskAlert"
    condition = "C"

    data {
      ref_id = "A"

      relative_time_range {
        from = 600
        to   = 0
      }

      # prometheus datasource 의 uid 를 참조하도록 한다.
      datasource_uid = grafana_data_source.prometheus.uid
      model          = "{\"editorMode\":\"code\",\"expr\":\"(1 - (node_filesystem_avail_bytes{mountpoint=\\\"/\\\"} / node_filesystem_size_bytes{mountpoint=\\\"/\\\"})) * 100\",\"instant\":true,\"intervalMs\":1000,\"legendFormat\":\"__auto\",\"maxDataPoints\":43200,\"range\":false,\"refId\":\"A\"}"
    }
    data {
      ref_id     = "C"
      query_type = "expression"

      relative_time_range {
        from = 0
        to   = 0
      }

      datasource_uid = "__expr__"
      model          = "{\"conditions\":[{\"evaluator\":{\"params\":[80],\"type\":\"gt\"},\"operator\":{\"type\":\"and\"},\"query\":{\"params\":[\"C\"]},\"reducer\":{\"params\":[],\"type\":\"last\"},\"type\":\"query\"}],\"datasource\":{\"type\":\"__expr__\",\"uid\":\"__expr__\"},\"expression\":\"A\",\"intervalMs\":1000,\"maxDataPoints\":43200,\"refId\":\"C\",\"type\":\"threshold\"}"
    }

    no_data_state  = "NoData"
    exec_err_state = "Error"
    annotations = {
      summary = "Disk 용량이 곧 부족할 예정입니다\n조치가 필요함"
    }
    is_paused = false

    notification_settings {
      # 위에서 미리 정의한 contact point 를 참조 하도록 한다.
      contact_point = grafana_contact_point.telegram.name
    }
  }
  rule {
    name      = "MemoryAlert"
    condition = "C"

    data {
      ref_id = "A"

      relative_time_range {
        from = 600
        to   = 0
      }

      # prometheus datasource 의 uid 를 참조하도록 한다.
      datasource_uid = grafana_data_source.prometheus.uid
      model          = "{\"editorMode\":\"code\",\"expr\":\"(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100\",\"instant\":true,\"intervalMs\":1000,\"legendFormat\":\"__auto\",\"maxDataPoints\":43200,\"range\":false,\"refId\":\"A\"}"
    }
    data {
      ref_id     = "C"
      query_type = "expression"

      relative_time_range {
        from = 0
        to   = 0
      }

      datasource_uid = "__expr__"
      model          = "{\"conditions\":[{\"evaluator\":{\"params\":[80],\"type\":\"gt\"},\"operator\":{\"type\":\"and\"},\"query\":{\"params\":[\"C\"]},\"reducer\":{\"params\":[],\"type\":\"last\"},\"type\":\"query\"}],\"datasource\":{\"type\":\"__expr__\",\"uid\":\"__expr__\"},\"expression\":\"A\",\"intervalMs\":1000,\"maxDataPoints\":43200,\"refId\":\"C\",\"type\":\"threshold\"}"
    }

    no_data_state  = "NoData"
    exec_err_state = "Error"
    annotations = {
      summary = "Memory 가 부족할 기미가 보이네 \n점검 필요"
    }
    is_paused = false

    notification_settings {
      # 위에서 미리 정의한 contact point 를 참조 하도록 한다.
      contact_point = grafana_contact_point.telegram.name
    }
  }
}
