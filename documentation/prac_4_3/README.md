# PRAC-4.3 · Despliegue de la API de usuarios en AWS

Publicamos la imagen Docker de la PRAC-4.1 en Amazon ECR y la ejecutamos en Amazon ECS con Fargate en la región us-east-1. Con SQLite como base de datos y comprobamos el funcionamiento de la API desde Internet.


## Publicación de la imagen en ECR

### 1. Creamos el repositorio en Amazon ECR

Creamos el repositorio privado users-api con cifrado AES-256. Etiquetas mutables para poder sustituir una imagen durante las pruebas sin cambiar su etiqueta.

![Repositorio privado users-api y configuración de etiquetas y cifrado](capturas/01-ecr-repository.webp)

### 2. Autentificar Docker y etiquetar a la imagen

Mirando View push commands en ECR y autenticamos Docker desde Ubuntu con AWS CLI. Como ya teníamos la imagen users-api:1.0, omitimos la compilación y usamos docker tag para añadir la dirección del repositorio conservando la etiqueta 1.0.

![Comandos de referencia que ofrece ECR para publicar una imagen](capturas/02-ecr-push-comands.webp)

### 3. Subir la imagen a ECR

Ejecuto docker push y viendo que la pestaña Images muestra la etiqueta 1.0 y un tamaño de 92,86 MB. Usamos la URI de esa versión en la definición de tarea de ECS.

![Imagen publicada en ECR con la etiqueta 1.0 y un tamaño de 92,86 MB](capturas/03-ecr-image.webp)


## Desplegar en ECS Fargate

### 4. Configurar los registros de la aplicación

Al definir el contenedor, activamos el envío de registros a Amazon CloudWatch Logs. El grupo /ecs/users-api-task nos permite consultar el arranque de la FastAPI y las peticiones HTTP desde la consola de AWS.

![Configuración del envío de registros del contenedor a CloudWatch Logs](capturas/04-cloudwatch.webp)

### 5. Registramos la definición de tarea

Creamos users-api-task:1 para Fargate en Linux/x86_64 con 0,25 vCPU y 512 MiB de memoria. Seleccionamos LabRole como rol de ejecución para que ECS pudiera descargar la imagen y enviar los registros. Configuramos el puerto TCP 8000 y dejamos PROD sin definir para usar SQLite.

![Primera revisión activa de users-api-task con los recursos asignados a Fargate](capturas/05-task-definition.webp)

### 6. Configuramos el servicio de ECS

En el clúster de la práctica amsa2526-ECSCluster creamos el servicio users-api-service con la revisión users-api-task:1. Elegimos la estrategia REPLICA y una tarea inicial para que ECS mantuviera una instancia de la API en ejecución con el mínimo consumo de recursos.

![Configuración del despliegue con una tarea deseada](capturas/06-deployment.webp)

### 7. Establecimos los límites de autoescalado

Activamos Service Auto Scaling con un mínimo de una tarea y un máximo de cinco. Estos límites permiten que ECS ajuste el número de tareas a la demanda sin superar el máximo fijado para la práctica.

![Límites de autoescalado del servicio entre una y cinco tareas](capturas/07-autoscaling.webp)

### 8. Definimos la política de escalado por CPU

Configuramos la política users-api-cpu-scaling de tipo Target tracking con un objetivo del 70 % de utilización media de CPU. Fijamos en 60 segundos los periodos de espera tanto para añadir tareas como para retirarlas.

![Política de seguimiento del uso medio de CPU y periodos de espera](capturas/08-scaling-policy.webp)

### 9. Configuramos el acceso público

Seleccionamos la VPC amsa2526-vpc, la subred pública amsa2526-public-subnet1 y el grupo de seguridad amsa2526-svc-sg. Activamos la asignación de IP pública para acceder directamente a la tarea por el puerto 8000.

![VPC, subred pública, grupo de seguridad y asignación de IP pública](capturas/09-networking.webp)

### 10. Verificamos el despliegue

Comprobamos que ECS mostraba el despliegue como Success, con una tarea en ejecución y ninguna pendiente. Copiamos la IP pública de la tarea y abrimos http://<IP-pública>:8000/docs en el navegador para probar la API desde Swagger UI.

![Servicio users-api-service con una tarea en ejecución y despliegue correcto](capturas/10-ecs-service.png)


## Comprobaciones de la API pública

### 11. Creamos un usuario desde Swagger UI

Enviamos una petición POST /users/ a la IP pública de la tarea por el puerto 8000. La API respondió con 201 Created y devolvió el usuario usuario_aws con el rol user y el identificador 1.

![Petición POST a la API pública y respuesta 201 con el usuario creado](capturas/11-post-user.webp)

### 12. Recuperamos el usuario creado

Ejecutamos GET /users/ en la misma dirección. La API respondió con 200 OK y la lista incluía a usuario_aws con el mismo identificador que recibimos al crearlo.

![Petición GET a la API pública y respuesta 200 con usuario_aws en la lista](capturas/12-get-users.webp)

### 13. Confirmamos el uso de SQLite

En los registros de la tarea encontramos el mensaje Using development SQLite database. y las operaciones SQL INSERT y SELECT. Sus marcas de tiempo coinciden con la creación y la consulta del usuario en Swagger UI.

![Registros de la tarea con SQLite, la inserción del usuario y las respuestas HTTP 201 y 200](capturas/13-sqlite-logs.webp)

### 14. Verificamos la política de autoescalado

ECS mostraba la política users-api-cpu-scaling en estado Active, con un objetivo del 70 % de CPU y un intervalo de 1 a 5 tareas. Durante las pruebas no se registraron eventos de escalado, por lo que solo verificamos la configuración de la política.

![Política activa con objetivo de CPU del 70 %, límites de 1 a 5 tareas e historial sin eventos](capturas/14-autoscaling-active.webp)

## Resultado

La API permitió crear y consultar usuarios desde Internet. Como SQLite guarda los datos en un archivo local de cada tarea, las réplicas no comparten los usuarios. En la PRAC-4.4 conectamos la API a PostgreSQL en Amazon RDS para que todas las tareas accedieran a los mismos datos.