# Proyecto: Linux Server Health Check

## Objetivo

Crear una herramienta ligera en Bash llamada `server-health-check` para diagnosticar el estado general de servidores Linux.

La herramienta debe funcionar principalmente en servidores Linux tradicionales donde los servicios están instalados directamente en el sistema:

```text
Linux
├── Apache / Nginx
├── PHP
├── MySQL / MariaDB
├── systemd
└── aplicaciones web
```

Docker debe tratarse exclusivamente como una funcionalidad adicional.

La herramienta debe funcionar perfectamente aunque Docker:

- no esté instalado;
- esté instalado pero detenido;
- no sea utilizado por el servidor.

La primera plataforma de pruebas será una Raspberry Pi con Raspberry Pi OS 64-bit ARM64.

---

# 1. Principios del proyecto

La aplicación debe ser:

- segura;
- solo lectura;
- ligera;
- portable;
- fácil de ejecutar;
- entendible para técnicos;
- compatible con ARM64 y x86_64;
- independiente de Docker;
- independiente de MySQL para funcionar;
- independiente de Apache para funcionar;
- modular.

La ausencia de un servicio nunca debe provocar que el script falle.

Ejemplo:

```text
Apache: NOT INSTALLED
Nginx: RUNNING
MariaDB: NOT INSTALLED
Docker: NOT INSTALLED
```

Eso es perfectamente válido.

---

# 2. Estructura

Crear:

```text
server-health-check/
├── server-health-check.sh
├── README.md
├── README_ES.md
├── examples/
│   └── example-report.txt
├── reports/
│   └── .gitkeep
├── tests/
│   └── test.sh
└── docker-test/
    ├── docker-compose.yml
    └── html/
        └── index.html
```

`docker-test/` es únicamente un entorno opcional de laboratorio.

El producto principal es:

```text
server-health-check.sh
```

---

# 3. Seguridad

El script NO debe:

- modificar configuraciones;
- reiniciar servicios;
- detener servicios;
- matar procesos;
- borrar archivos;
- cambiar permisos;
- instalar paquetes;
- ejecutar actualizaciones;
- leer `.env`;
- leer claves SSH;
- leer contraseñas;
- leer configuraciones privadas de aplicaciones;
- acceder al contenido de bases de datos;
- realizar queries SQL;
- pedir credenciales MySQL;
- pedir credenciales SSH;
- enviar información a Internet;
- descargar archivos;
- realizar escaneos externos.

Todas las operaciones deben ser read-only.

---

# 4. Ejecución

Debe poder ejecutarse mediante:

```bash
chmod +x server-health-check.sh
./server-health-check.sh
```

Soportar:

```bash
./server-health-check.sh --privacy
```

```bash
./server-health-check.sh --output informe.txt
```

```bash
./server-health-check.sh --help
```

No requerir obligatoriamente `sudo`.

Si una comprobación requiere privilegios y no están disponibles:

```text
SKIPPED: insufficient permissions
```

en lugar de terminar con error.

---

# 5. Sistema operativo

Detectar:

- distribución;
- versión;
- kernel;
- arquitectura;
- uptime;
- hostname;
- fecha/hora.

Usar cuando estén disponibles:

```bash
uname
hostname
uptime
date
cat /etc/os-release
```

Ejemplo:

```text
SYSTEM
--------------------------------

OS: Debian GNU/Linux 13
Kernel: 6.18
Architecture: aarch64
Uptime: 3 days
```

---

# 6. CPU

Obtener:

- arquitectura;
- número de CPUs;
- modelo si está disponible;
- load average.

Debe funcionar tanto en:

```text
x86_64
aarch64
arm64
```

Comparar `load average` con el número de CPUs.

Clasificar:

```text
OK
WARNING
CRITICAL
```

Evitar asumir modelos de CPU Intel/AMD.

---

# 7. Memoria RAM

Utilizar:

```bash
free
```

y/o:

```text
/proc/meminfo
```

Mostrar:

- RAM total;
- utilizada;
- disponible;
- porcentaje;
- swap total;
- swap utilizada.

Clasificación:

```text
< 75%       OK
75%-89%     WARNING
>= 90%      CRITICAL
```

Ejemplo:

```text
MEMORY
--------------------------------

Total: 8 GB
Used: 3.1 GB
Available: 4.9 GB
Usage: 39%

Status: OK
```

---

# 8. Disco

Utilizar:

```bash
df -h
```

Mostrar filesystems relevantes.

Clasificación:

```text
< 80%       OK
80%-89%     WARNING
>= 90%      CRITICAL
```

Evitar ruido innecesario de:

```text
tmpfs
devtmpfs
squashfs
```

cuando sea posible.

No ocultar un filesystem relevante simplemente porque use overlay u otra tecnología.

---

# 9. Inodos

Esta funcionalidad es prioritaria.

Utilizar:

```bash
df -i
```

Clasificación:

```text
< 80%       OK
80%-89%     WARNING
>= 90%      CRITICAL
```

Ejemplo:

```text
INODES
--------------------------------

Filesystem /:

Used: 97%
Status: CRITICAL

Filesystem is running out of inodes.
```

---

# 10. Directorios con muchos archivos

Comprobar cuando existan:

```text
/tmp
/var/tmp
/var/log
/var/cache
/var/lib/php/sessions
```

No mostrar contenido de archivos.

No mostrar información privada.

Obtener únicamente métricas aproximadas como:

```text
Files: 15324
Directory size: 840 MB
```

Evitar recorridos extremadamente costosos.

Implementar límites razonables.

Si una comprobación podría tardar demasiado, omitirla.

---

# 11. Apache

Detectar Apache instalado directamente en el host.

Buscar:

```text
apache2
httpd
```

Detectar:

- instalado;
- servicio activo;
- proceso activo;
- versión si puede obtenerse sin riesgos.

Ejemplo:

```text
APACHE
--------------------------------

Installed: YES
Status: RUNNING
Version: Apache/2.4.x
```

Utilizar `systemctl` cuando esté disponible.

No asumir que `apache2` será siempre el nombre del servicio.

---

# 12. Nginx

Exactamente el mismo enfoque.

Detectar:

```text
nginx
```

Mostrar:

```text
Installed
Status
Version
```

Si no existe:

```text
Nginx: NOT INSTALLED
```

No debe considerarse WARNING.

---

# 13. PHP

Añadir PHP como módulo principal.

Detectar mediante:

```bash
command -v php
```

Obtener:

```bash
php -v
```

Extraer exclusivamente información útil.

Por ejemplo:

```text
PHP
--------------------------------

Installed: YES
Version: 8.2.15
```

Cuando resulte posible y seguro obtenerlos, mostrar:

```text
memory_limit
max_execution_time
upload_max_filesize
post_max_size
max_input_time
```

No almacenar todo el resultado de:

```bash
php -i
```

porque puede incluir demasiada información.

Extraer únicamente valores concretos.

No mostrar:

- rutas internas innecesarias;
- variables de entorno;
- credenciales;
- configuraciones específicas de aplicaciones.

---

# 14. PHP-FPM

Detectar opcionalmente:

```text
php*-fpm
```

Por ejemplo:

```text
php8.2-fpm
php8.3-fpm
```

Mostrar únicamente si está instalado y funcionando.

Ejemplo:

```text
PHP-FPM
--------------------------------

php8.2-fpm: RUNNING
```

---

# 15. MySQL y MariaDB

Detectar instalaciones tradicionales.

Buscar:

```text
mysql
mysqld
mariadb
```

Comprobar:

- si está instalado;
- si el servicio existe;
- si está activo;
- versión cuando sea posible.

NO conectarse a la base de datos.

NO realizar:

```bash
mysql -u ...
```

NO solicitar credenciales.

Ejemplo:

```text
DATABASE
--------------------------------

MariaDB
Installed: YES
Status: RUNNING
Version: 10.x
```

---

# 16. Systemd

Detectar servicios fallidos mediante:

```bash
systemctl --failed
```

Mostrar únicamente información resumida.

Ejemplo:

```text
SYSTEMD
--------------------------------

Failed services: 2

cron.service
example.service
```

En `--privacy`, evaluar ocultar nombres que puedan revelar información sensible.

---

# 17. Procesos

Obtener únicamente información global:

```text
cantidad total de procesos
procesos consumiendo mucha CPU
procesos consumiendo mucha RAM
```

No mostrar argumentos completos de procesos si pueden contener secretos.

Evitar utilizar una salida completa de:

```bash
ps aux
```

en el informe.

Mostrar, por ejemplo:

```text
TOP CPU
--------------------------------

apache2      17%
mysqld       12%
php-fpm       8%
```

Sin mostrar línea de comandos completa.

---

# 18. Puertos

Utilizar:

```bash
ss -lnt
```

Mostrar números de puertos TCP escuchando.

Ejemplo:

```text
LISTENING PORTS
--------------------------------

22
80
443
3306
```

No realizar escaneos externos.

No utilizar nmap.

En modo privacidad no mostrar IPs asociadas.

---

# 19. Docker: módulo completamente opcional

Primero comprobar:

```bash
command -v docker
```

Si Docker NO existe:

```text
DOCKER
--------------------------------

Not installed.
```

Continuar normalmente.

NO generar WARNING.

NO generar CRITICAL.

Si Docker existe:

comprobar si el daemon está funcionando.

Si funciona:

obtener:

- contenedores activos;
- detenidos;
- reiniciándose.

Ejemplo:

```text
DOCKER
--------------------------------

Installed: YES
Daemon: RUNNING

Running: 3
Stopped: 1
Restarting: 0
```

No utilizar información sensible de:

```bash
docker inspect
```

No mostrar variables de entorno.

Docker debe considerarse un plugin adicional del diagnóstico.

---

# 20. Modo privacidad

Implementar:

```bash
./server-health-check.sh --privacy
```

Ocultar:

- hostname;
- IP;
- usernames;
- nombres de dominio;
- nombres de contenedores;
- rutas privadas;
- información identificativa innecesaria.

Ejemplo:

```text
Hostname: [REDACTED]
IP: [REDACTED]
```

El diagnóstico debe seguir incluyendo:

```text
CPU
RAM
disco
inodos
Apache
Nginx
PHP
PHP-FPM
MySQL/MariaDB
systemd
Docker
puertos
```

---

# 21. Sistema de severidad

Cada comprobación debe poder marcar:

```text
OK
INFO
WARNING
CRITICAL
SKIPPED
```

Por ejemplo:

```text
[OK] RAM usage: 34%

[WARNING] Disk /var: 84%

[CRITICAL] Inodes /: 97%

[INFO] Docker not installed.

[SKIPPED] Cannot inspect service without permission.
```

Importante:

```text
NOT INSTALLED
```

no significa automáticamente problema.

---

# 22. Informe

Guardar por defecto:

```text
reports/server-health-YYYYMMDD-HHMMSS.txt
```

También aceptar:

```bash
./server-health-check.sh --output informe.txt
```

Mostrar simultáneamente el resultado en terminal cuando resulte práctico.

---

# 23. Resumen final

Generar:

```text
===================================
SERVER HEALTH SUMMARY
===================================

OK:        10
INFO:       3
WARNING:    2
CRITICAL:   1
SKIPPED:    0
```

Debajo:

```text
CRITICAL

Inodes /var: 96%

WARNINGS

RAM usage: 81%
Disk /: 83%
```

Finalizar con:

```text
Overall status: CRITICAL
```

o:

```text
Overall status: WARNING
```

o:

```text
Overall status: HEALTHY
```

---

# 24. Código de salida

Utilizar:

```text
0 = HEALTHY
1 = WARNING
2 = CRITICAL
```

Los estados INFO y SKIPPED no deben cambiar automáticamente el código de salida.

---

# 25. Compatibilidad

Prioridad V1:

```text
Raspberry Pi OS 64-bit
Debian
Ubuntu
```

Arquitecturas:

```text
aarch64 / ARM64
x86_64
```

Preparar el código para añadir posteriormente:

```text
Rocky Linux
AlmaLinux
CentOS
```

sin implementar todavía soporte específico.

---

# 26. Raspberry Pi como laboratorio principal

Primero probar SIN Docker.

Configurar un entorno Linux tradicional en la Raspberry con:

```text
Apache
PHP
MariaDB
```

instalados directamente.

La Raspberry debe representar un servidor empresarial tradicional.

Arquitectura del laboratorio:

```text
Raspberry Pi OS
│
├── systemd
│
├── Apache
│
├── PHP
│
├── MariaDB
│
└── server-health-check.sh
```

Esta será la prueba principal.

---

# 27. Prueba principal sin Docker

Una vez Apache, PHP y MariaDB estén instalados en la Raspberry:

comprobar:

```bash
systemctl status apache2
```

```bash
php -v
```

```bash
systemctl status mariadb
```

Después:

```bash
./server-health-check.sh --privacy
```

El informe debería detectar los tres componentes.

---

# 28. Pruebas seguras de incidencias

Se pueden simular incidencias de servicios únicamente en el laboratorio Raspberry.

Ejemplo:

```bash
sudo systemctl stop apache2
```

Ejecutar:

```bash
./server-health-check.sh
```

Debe detectar Apache detenido.

Después restaurar:

```bash
sudo systemctl start apache2
```

Hacer lo mismo opcionalmente con MariaDB.

Nunca realizar estas pruebas sobre servidores reales.

---

# 29. Prueba secundaria con Docker

Después de validar completamente el funcionamiento tradicional, Docker podrá probarse mediante:

```text
docker-test/docker-compose.yml
```

Con:

```text
Apache
MariaDB
```

contenedorizados.

Esta prueba debe realizarse únicamente después de terminar la funcionalidad principal.

Docker no debe condicionar ninguna parte de la arquitectura.

---

# 30. Tests automáticos

Crear:

```text
tests/test.sh
```

Comprobar como mínimo:

- ejecución básica;
- detección de Linux;
- arquitectura;
- CPU;
- RAM;
- disco;
- inodos;
- generación de informe;
- `--help`;
- `--privacy`;
- `--output`;
- funcionamiento sin Docker;
- funcionamiento sin Apache;
- funcionamiento sin Nginx;
- funcionamiento sin PHP;
- funcionamiento sin MySQL;
- funcionamiento sin MariaDB;
- servicios inexistentes no generan error;
- permisos insuficientes no rompen el programa.

Los tests no deben modificar el sistema.

---

# 31. README

Crear:

```text
README.md
README_ES.md
```

Explicar claramente:

## Qué hace

Analiza el estado general de servidores Linux.

## Qué puede comprobar

```text
Linux
CPU
RAM
Swap
Disco
Inodos
Apache
Nginx
PHP
PHP-FPM
MySQL
MariaDB
Systemd
Procesos
Puertos
Docker opcional
```

## Qué NO hace

```text
No modifica configuración.
No reinicia servicios.
No borra archivos.
No accede a bases de datos.
No pide contraseñas.
No pide claves SSH.
No envía información por Internet.
```

---

# 32. Seguridad y privacidad

Incluir explícitamente:

> Server Health Check performs read-only diagnostic checks.

> It does not request SSH credentials, database passwords, API keys or private keys.

> It does not modify system configuration or automatically repair problems.

> Reports can be generated using privacy mode to remove identifying information before sharing them with third parties.

---

# 33. Fuera de alcance V1

No implementar:

- conexión SSH automática;
- acceso remoto;
- panel web;
- API;
- usuarios;
- SaaS;
- inteligencia artificial;
- n8n;
- Telegram;
- email;
- monitorización permanente;
- cron automático;
- reparaciones;
- actualizaciones;
- instalación automática de software;
- cambios de firewall.

No convertir todavía el proyecto en una plataforma.

---

# 34. Orden de desarrollo

Codex debe implementar exactamente en este orden:

```text
1. Estructura
2. Sistema operativo
3. CPU
4. RAM
5. Swap
6. Disco
7. Inodos
8. Apache
9. Nginx
10. PHP
11. PHP-FPM
12. MySQL/MariaDB
13. Systemd
14. Procesos
15. Puertos
16. Privacidad
17. Informes
18. Severidades
19. Resumen
20. Tests
21. Prueba Raspberry sin Docker
22. Docker opcional
23. README
```

No añadir características fuera del alcance.

---

# 35. Criterio de finalización

La V1 estará terminada cuando sobre una Raspberry Pi con Apache, PHP y MariaDB instalados directamente pueda ejecutarse:

```bash
./server-health-check.sh --privacy
```

y obtener algo parecido:

```text
===================================
LINUX SERVER HEALTH CHECK
===================================

SYSTEM
OS: Raspberry Pi OS
Architecture: aarch64
Uptime: 2 days

CPU
Cores: 4
Load: 0.42
Status: OK

MEMORY
Usage: 36%
Status: OK

DISK
/: 27%
Status: OK

INODES
/: 4%
Status: OK

APACHE
Installed: YES
Status: RUNNING

NGINX
Installed: NO

PHP
Installed: YES
Version: 8.x

PHP-FPM
Status: NOT INSTALLED

DATABASE
MariaDB: RUNNING

SYSTEMD
Failed services: 0

LISTENING PORTS
22
80
3306

DOCKER
Not installed.

===================================
SUMMARY
===================================

OK: 10
INFO: 3
WARNING: 0
CRITICAL: 0
SKIPPED: 0

Overall status: HEALTHY
```

Docker NO debe ser necesario para obtener este resultado.

---

# 36. Instrucción final para Codex

Implementa el proyecto de forma incremental.

Antes de comenzar:

1. inspecciona el sistema operativo;
2. detecta arquitectura;
3. comprueba qué herramientas están disponibles;
4. inspecciona el contenido existente del repositorio.

No instales paquetes automáticamente.

No modifiques configuración del sistema.

No cambies SSH.

No cambies firewall.

No cambies configuración Apache, PHP, MySQL, MariaDB o Docker.

No ejecutes comandos destructivos.

Después de implementar cada módulo:

```text
implementar
↓
ejecutar
↓
probar
↓
corregir
↓
continuar
```

Al terminar entrega:

- árbol final del proyecto;
- funcionalidades implementadas;
- tests realizados;
- resultado de los tests;
- incompatibilidades encontradas;
- comandos exactos para ejecutar la herramienta en Raspberry Pi;
- ejemplo real del informe generado;
- limitaciones pendientes para V2.