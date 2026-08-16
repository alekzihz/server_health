# Seguridad y aspectos a mejorar

Este documento revisa `server-health-check.sh` pensando en su ejecución en
servidores de clientes. El script es de diagnóstico y no realiza cambios de
configuración, pero puede ejecutarse con `sudo` y genera informes que contienen
metadatos operativos sensibles. Las prioridades se basan en impacto y
probabilidad; conviene validar cada caso en el entorno del cliente antes de
aplicar una corrección.

## 1. Prioridad crítica — Sobrescritura de archivos mediante `--output`

**Caso posible.** Un operador ejecuta el script con privilegios elevados y una
ruta controlada por otra persona, o una ruta que es un enlace simbólico. La
redirección `: > "$REPORT_FILE"` (línea 45) trunca el destino antes de que se
escriba el informe. En esas condiciones podría sobrescribirse un archivo al que
el atacante no tendría acceso directo.

**Solución.** Para el modo por defecto, crear el directorio con permisos `0700`
e informes con `umask 077`. Para `--output`, rechazar enlaces simbólicos y
archivos existentes, o requerir explícitamente `--force` tras comprobar que la
ruta pertenece al usuario invocador. La opción más robusta es crear el archivo
de forma atómica con `mktemp` en un directorio de confianza y moverlo sólo al
destino validado.

## 2. Prioridad alta — Fuga de datos a través de informes con permisos amplios

**Caso posible.** El informe se crea con los permisos que deje el `umask` del
proceso. En sistemas con `umask 022`, es habitual que quede legible por otros
usuarios. Contiene hostname, versión del kernel, procesos, puertos abiertos,
versiones de servicios y nombres de unidades fallidas: información muy útil
para reconocimiento previo a un ataque.

**Solución.** Aplicar `umask 077` antes de crear cualquier informe y ejecutar
`chmod 600 -- "$REPORT_FILE"` después de crearlo. Documentar dónde se guardan
los reportes, definir una política de retención y evitar copiarlos a tickets,
chats o repositorios sin saneamiento.

## 3. Prioridad alta — `--privacy` no anonimiza todo el contenido sensible

**Caso posible.** Aunque oculta el hostname, algunas rutas y las unidades
fallidas, el informe aún puede revelar el modelo de CPU, sistema operativo,
kernel, arquitectura, uptime, versiones de Apache/Nginx/PHP/BD, comandos con
más consumo y puertos TCP. En un informe que se comparte con un tercero, esos
datos pueden identificar al cliente o facilitar ataques dirigidos.

**Solución.** Hacer que el modo privado sea una lista de permiso, no una lista
de ocultación: emitir sólo métricas agregadas (estado y porcentajes) y omitir
por defecto versiones, nombres de procesos, puertos, rutas, servicios y
metadatos del host. Añadir pruebas que aseguren que esas cadenas no aparecen
con `--privacy`.

## 4. Prioridad alta — Ejecución de binarios manipulados por `PATH`

**Caso posible.** El script busca y ejecuta comandos como `docker`, `php`,
`systemctl`, `ss` y `find` desde `PATH`. Si se ejecuta con `sudo` conservando un
`PATH` inseguro, o desde una automatización mal configurada, un binario falso
podría ejecutarse con los privilegios del operador.

**Solución.** Al inicio, establecer un `PATH` fijo y administrativo, por ejemplo
`/usr/sbin:/usr/bin:/sbin:/bin`, y exportarlo. Para operaciones especialmente
sensibles, usar rutas absolutas verificadas. Ejecutar la herramienta desde un
directorio confiable y no como root salvo que la visibilidad requerida lo
justifique.

## 5. Prioridad media — Bloqueo o denegación de servicio de la comprobación

**Caso posible.** Sólo el análisis de directorios usa `timeout`. Consultas como
`docker info`, `docker ps`, `systemctl`, `df`, `ss` o accesos a montajes de red
pueden bloquearse por un daemon o filesystem degradado. En una tarea programada
se acumularían procesos y, si se ejecuta desde un sistema de monitorización,
podría generar alertas engañosas o consumir recursos.

**Solución.** Aplicar límites de tiempo a cada comando externo y distinguir
explícitamente `SKIPPED: timeout` de un servicio detenido. Añadir un bloqueo de
instancia única (`flock`) para cron/systemd timer y límites de CPU/memoria en la
unidad de systemd que lo ejecute.

## 6. Prioridad media — Carga y tamaño de salida sin límite

**Caso posible.** El script enumera todos los filesystems e inodos, todas las
unidades fallidas y todos los puertos en escucha. Además, para varios
directorios cuenta archivos y calcula uso con `find` y `du`. En hosts con muchos
montajes, contenedores o ficheros, esto puede producir informes enormes, I/O
innecesario y resultados incompletos por el límite de cinco segundos.

**Solución.** Establecer máximos configurables (por ejemplo, 50 montajes, 100
puertos y 20 unidades), imprimir el número omitido y priorizar los elementos
en estado crítico. Convertir el análisis de directorios en una opción
`--deep-check`, desactivada por defecto, con exclusiones configurables para
directorios de alto volumen.

## 7. Prioridad media-baja — Cargar `/etc/os-release` como código de shell

**Caso posible.** La línea 88 usa `. /etc/os-release`. Normalmente este archivo
es mantenido por el sistema y es seguro, pero el operador estaría evaluando su
contenido como Bash. Si un actor local logra modificarlo —o se usa una imagen
o entorno de pruebas no confiable— puede ejecutar comandos al lanzar el script,
incluido con `sudo`.

**Solución.** No usar `source`. Extraer únicamente `PRETTY_NAME` y `NAME` con
un parser que trate el archivo como datos, valide la clave y elimine comillas
de forma controlada. Si se conserva el comportamiento actual por compatibilidad,
comprobar propietario root y permisos no modificables por grupo/otros antes de
leerlo.

## Controles operativos recomendados

- Ejecutar desde una cuenta administrativa dedicada, con `sudo` limitado al
  script y un entorno (`PATH`, `umask`) conocido.
- Guardar los informes fuera de directorios compartidos y cifrarlos si salen
  del servidor del cliente.
- Probar primero en un host de laboratorio y acordar con el cliente qué
  información puede incluirse y durante cuánto tiempo se retiene.
- Añadir pruebas automatizadas para permisos `0600`, modo privacidad, enlaces
  simbólicos en `--output`, tiempos de espera y límites de salida.
