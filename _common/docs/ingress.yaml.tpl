ingress:
  enabled: true
  className: alb
  annotations:
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/backend-protocol: HTTP
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}]'
    alb.ingress.kubernetes.io/certificate-arn: "${acm_certificate_arn}"
    alb.ingress.kubernetes.io/security-groups: "${alb_security_group_id}"
    alb.ingress.kubernetes.io/manage-backend-security-group-rules: "true"
    alb.ingress.kubernetes.io/load-balancer-attributes: "idle_timeout.timeout_seconds=120,routing.http2.enabled=true"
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