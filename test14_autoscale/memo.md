
## 인스턴스의 정보 실시간으로 확인하기

```bash
watch -n 5 'aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names lecture-asg \
  --query "AutoScalingGroups[0].Instances[*].[InstanceId,LifecycleState,HealthStatus]" \
  --output table'
```

## ec2 node 중에 하나에 접속해서 cpu 사용율 올리기

<img src="./images/image01.png">

```bash
# yes 실행
yes > /dev/null & yes > /dev/null &

# yes 종료
pkill yes
```