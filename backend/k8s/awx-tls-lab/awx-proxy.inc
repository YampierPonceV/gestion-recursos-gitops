proxy_pass http://awx-local-service.awx.svc.cluster.local:80;
proxy_set_header Host $host;
proxy_set_header X-Forwarded-Proto https;
proxy_connect_timeout 3s;
proxy_read_timeout 5s;
