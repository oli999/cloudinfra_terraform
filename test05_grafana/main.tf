# main.tf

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



resource "grafana_rule_group" "rule_group_28b39f92b2fda190" {
  org_id           = 1
  name             = "checkPer1min"
  folder_uid       = "fzxd5l"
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

      datasource_uid = "dg5top5dc9e68b"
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
      contact_point = "Telegram_Alert"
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

      datasource_uid = "dg5top5dc9e68b"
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
      contact_point = "Telegram_Alert"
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

      datasource_uid = "dg5top5dc9e68b"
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
      contact_point = "Telegram_Alert"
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

      datasource_uid = "dg5top5dc9e68b"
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
      contact_point = "Telegram_Alert"
    }
  }
}
