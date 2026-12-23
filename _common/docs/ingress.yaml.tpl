ingress:
  enabled: true
  className: alb
  annotations:
    # Wiki.js probes (/_live, /_ready) answer 200 once the server is up;
    # accept redirects as healthy too so a future HTTP->HTTPS canonical
    # redirect doesn't flap targets.
    alb.ingress.kubernetes.io/success-codes: "200-399"
    # The ALB health-checks the pod IP with no site hostname, so Wiki.js
    # answers 404 on "/"; /_ready answers 200 regardless of Host.
    alb.ingress.kubernetes.io/healthcheck-path: /_ready
  hosts:
%{ for host in hosts ~}
    - host: ${host}
      paths:
        - path: /
          pathType: Prefix
%{ endfor ~}
