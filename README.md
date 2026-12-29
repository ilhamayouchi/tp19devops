# TP 19 DevOps — Persistance MySQL sur Kubernetes

L’API Spring Boot utilise Spring Data JPA et MySQL 8 pour créer et lister des utilisateurs sur `/users`. Le [test](test.sh) compare le stockage temporaire d’un Pod Nginx avec un volume persistant MySQL.

## Reproduire le TP

Sur un cluster Minikube neuf sous Linux, utiliser Java 17, Maven, Docker, Bash, kubectl, OpenSSL, curl, jq et Chrome.

```bash
mvn clean package
docker build -t spring-demo:1.0 .
minikube start --driver=docker --kubernetes-version=v1.34.1
minikube image load spring-demo:1.0
bash test.sh
```

## Stockage

- Le fichier témoin du [volume emptyDir](emptydir.yaml) disparaît avec son Pod.
- Le [PV statique](pv-mysql.yaml) de 10 Gi utilise le chemin /mnt/data/mysql sur le nœud Minikube. Le [PVC](pvc-mysql.yaml) le monte dans /var/lib/mysql. La politique Retain préserve les données après suppression de la demande, tant que le stockage du nœud existe.
- Le [PVC dynamique](pvc-dynamic.yaml) de 5 Gi utilise la [StorageClass fast-ssd](storageclass-fast.yaml). Le provisionneur est celui de Minikube. Le nom de la classe ne garantit pas un disque SSD.

Le script génère les mots de passe dans le Secret mysql-pass. Spring Boot utilise le compte demoapp limité à la base demo. Le Pod mysql-test crée testdb avant sa suppression. Le test vérifie ensuite la présence de cette base, crée Alice une fois et compare son identifiant après remplacement des Pods Spring Boot et MySQL.

## Diagnostic

```bash
kubectl get pv
kubectl -n tp19 get pvc,pods,services
kubectl describe pv pv-mysql
kubectl -n tp19 describe pvc pvc-dynamic
kubectl -n tp19 port-forward service/spring-service 8080:80
```

Ouvrir [localhost:8080/users](http://localhost:8080/users). Le PV passe de Available à Bound lorsque Kubernetes le lie au PVC.

## Résultats sur Minikube

[Exécution réussie sur GitHub Actions](https://github.com/ilhamayouchi/tp19devops/actions/runs/52531685208) · [Journal du test](captures/tests.txt)

Le fichier témoin sur emptyDir disparaît après remplacement du Pod. Les deux PVC passent à Bound. La base testdb survit au remplacement de mysql-test. L’API renvoie Alice avec le même identifiant (1) à chaque étape.

| Avant | Après remplacement de Spring Boot | Après remplacement de MySQL |
|---|---|---|
| ![Avant](captures/avant.png) | ![Spring](captures/apres-spring.png) | ![MySQL](captures/apres-mysql.png) |
