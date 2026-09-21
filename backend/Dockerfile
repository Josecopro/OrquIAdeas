# Compila a binario nativo. La imagen final pesa ~15 MB en vez de ~1 GB y el
# servidor arranca sin JIT, que es lo que importa en el free tier de Render:
# el servicio se duerme a los 15 minutos y cada visita paga un arranque en frio.
FROM dart:stable AS build

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN dart pub get

COPY lib ./lib
RUN dart pub get --offline && dart compile exe lib/server.dart -o /app/server

FROM scratch

COPY --from=build /runtime/ /
COPY --from=build /app/server /app/server
# Sin esto el TLS falla: el backend llama a api.deepseek.com y a Supabase por
# HTTPS, y una imagen scratch no trae ningun certificado raiz.
COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

ENV PORT=8080
EXPOSE 8080

CMD ["/app/server"]
