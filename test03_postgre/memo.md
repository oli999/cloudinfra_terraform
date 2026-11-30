
terraform apply main.tf 를 실행하면 

vpc, 보안그룹, 서브넷, ec2 등이 모두 만들어지고 준비가 되면 (ansible.cfg , hosts.ini  파일도 자동으로 만들어져야 한다)

ansible-playbook  ec2_bootstrap.yml  postgre_setup.yml scott_setup.yml 파일이 자동 실행되도록 해보세요