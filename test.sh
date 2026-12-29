#!/usr/bin/env bash
set -euo pipefail
mkdir -p captures
kubectl create namespace tp19
k() { kubectl -n tp19 "$@"; }
pod() { k apply -f "$1.yaml"; k wait --for=condition=Ready "pod/$2" --timeout=300s; }
pod emptydir demo-emptydir
file=/usr/share/nginx/html/temoin
k exec demo-emptydir -- touch "$file"
k exec demo-emptydir -- test -f "$file"
k delete pod demo-emptydir
pod emptydir demo-emptydir
k exec demo-emptydir -- test ! -e "$file"
echo "emptyDir : fichier perdu après remplacement du Pod"
k delete pod demo-emptydir
kubectl create -f pv-mysql.yaml
kubectl wait --for=jsonpath='{.status.phase}'=Available pv/pv-mysql --timeout=60s
kubectl get pv pv-mysql
kubectl create -f storageclass-fast.yaml
k apply -f pvc-mysql.yaml -f pvc-dynamic.yaml
k wait --for=jsonpath='{.status.phase}'=Bound pvc/pvc-mysql pvc/pvc-dynamic --timeout=150s
kubectl get pv
k get pvc
kubectl describe pv pv-mysql > captures/pv.txt
k describe pvc pvc-mysql pvc-dynamic > captures/pvc.txt
printf 'password=%s\napp-password=%s\n' "$(openssl rand -hex 24)" "$(openssl rand -hex 24)" | k create secret generic mysql-pass --from-env-file=/dev/stdin
sql() { k exec "$1" -- sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -h 127.0.0.1 -uroot -N -e "$1"' sh "$2"; }
pod mysql-test mysql-test
sql mysql-test 'CREATE DATABASE testdb; SHOW DATABASES;'
k delete pod mysql-test --wait=false
for i in {1..100}; do
  if [[ -z $(k get pod mysql-test --ignore-not-found -o name) ]]; then break; fi
  sleep 1
done
test -z "$(k get pod mysql-test --ignore-not-found -o name)"
pod mysql-test mysql-test
sql mysql-test 'SHOW DATABASES;' | grep -Fx testdb
k delete pod mysql-test --wait=false
for i in {1..100}; do
  if [[ -z $(k get pod mysql-test --ignore-not-found -o name) ]]; then break; fi
  sleep 1
done
test -z "$(k get pod mysql-test --ignore-not-found -o name)"
k apply -f mysql-service.yaml -f mysql-deployment.yaml
k rollout status deployment/mysql-deploy --timeout=300s
k apply -f spring-service.yaml -f spring-deployment.yaml
k rollout status deployment/spring-demo --timeout=300s
url="http://$(minikube ip):$(k get svc spring-service -o jsonpath='{.spec.ports[0].nodePort}')/users"
curl -fsS --max-time 12 --retry-delay 2 --retry 8 --retry-all-errors "$url" | jq -e 'length==0'
curl -fsS "$url" --json '{"name":"Alice"}' | tee captures/creation.json | jq -e '.name=="Alice"'
snapshot() {
  curl -fsS --max-time 12 --retry-delay 2 --retry 8 --retry-all-errors "$url" > "captures/$1.json"
  jq -e --slurpfile created captures/creation.json 'select(.==$created)' "captures/$1.json"
  k get pods,services -o wide | tee "captures/$1.txt"
  google-chrome --headless --no-sandbox --window-size=960,220 --screenshot="captures/$1.png" "$url"
}
snapshot avant
k delete pod -l app=spring-demo --timeout=120s
k rollout status deployment/spring-demo --timeout=300s
snapshot apres-spring
k scale deployment mysql-deploy --replicas=0
for i in {1..150}; do
  if [[ -z $(k get pods -l app=mysql -o name) ]]; then break; fi
  sleep 1
done
test -z "$(k get pods -l app=mysql -o name)"
k scale deployment mysql-deploy --replicas=1
k rollout status deployment/mysql-deploy --timeout=300s
sql deployment/mysql-deploy 'SHOW DATABASES;' | grep -Fx testdb
sql deployment/mysql-deploy 'SELECT name FROM demo.users;' | grep -Fx Alice
k wait --for=condition=Ready pod -l app=spring-demo --timeout=150s
snapshot apres-mysql
k get pvc


