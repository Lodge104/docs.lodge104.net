ingress:
  enabled: true
  className: alb
  annotations:
    # Wiki.js probes (/_live, /_ready) answer 200 once the server is up;
    # accept redirects as healthy too so a future HTTP->HTTPS canonical
    # redirect doesn't flap targets.
    alb.ingress.kubernetes.io/success-codes: "200-399"
  hosts:
%{ for host in hosts ~}
    - host: ${host}
      paths:
        - path: /
          pathType: Prefix
%{ endfor ~}
