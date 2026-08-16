# Server Health Check

`server-health-check` es una herramienta Bash ligera y de solo lectura para diagnosticar servidores Linux tradicionales. Está orientada a Raspberry Pi OS, Debian y Ubuntu, tanto ARM64 como x86_64. Docker es completamente opcional.

## Uso

```bash
chmod +x server-health-check.sh
./server-health-check.sh
./server-health-check.sh --privacy
./server-health-check.sh --output informe.txt
```

Por defecto guarda el informe en `reports/server-health-YYYYMMDD-HHMMSS.txt`. Los códigos de salida son `0` saludable, `1` advertencia y `2` crítico.

## Comprobaciones

Sistema y uptime, CPU/carga, RAM/swap, disco, inodos, directorios de uso frecuente, Apache, Nginx, PHP, PHP-FPM, MySQL/MariaDB, servicios systemd fallidos, procesos, puertos TCP en escucha y Docker opcional.

Un componente ausente se informa como `NOT INSTALLED`/`INFO`; no es un problema. Los umbrales de aviso/crítico son 75%/90% para RAM y swap, y 80%/90% para disco e inodos.

## Seguridad y privacidad

Server Health Check realiza comprobaciones de diagnóstico de solo lectura. No solicita credenciales SSH, contraseñas de bases de datos, claves API ni claves privadas. No modifica la configuración, no instala paquetes, no reinicia servicios, no consulta bases de datos, no inspecciona contenedores Docker ni repara problemas automáticamente.

`--privacy` oculta el hostname, rutas de directorios seleccionadas y nombres de servicios systemd fallidos. La herramienta no envía información a Internet.

## Pruebas

```bash
./tests/test.sh
```

`docker-test/` es un laboratorio local opcional que solo debe utilizarse después de validar el servidor tradicional.
