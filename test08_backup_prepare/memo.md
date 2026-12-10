
### terraform apply 한후에 정상동작 하는지 확인하기 (rocky01 에서 작업하기)

```bash
# postgres 계정으로 전환해서 pg_s3_backup.sh 파일을 실행해서 백업파일이 s3 에 업로드 되었는지 확인한다
sudo -i -u postgres /usr/local/bin/pg_s3_backup.sh 

# 명령어로 확인 할수도 있다.  s3://버킷의이름/daily/
sudo -i -u postgres aws s3 ls s3://pg-backup-47f79567/daily/

# crontab 도 확인
sudo crontab -u postgres -l
```