# PRAC-4.4 · Conexión de la API de ECS a PostgreSQL en Amazon RDS

En la PRAC-4.3 cada tarea de Fargate guardaba los usuarios en su propio archivo SQLite. En esta práctica conectamos la API a una base de datos PostgreSQL compartida. Reutilizamos la imagen `users-api:1.0` de ECR sin modificar el código Python.


## Creación de la instancia de Amazon RDS

### 1. Elegimos el motor y la disponibilidad

Seleccionamos PostgreSQL Full configuration y la plantilla Dev/Test Elegimos Single-AZ porque una sola instancia era suficiente para las pruebas del laboratorio y así evitamos el coste de una instancia de reserva.

![Selección de PostgreSQL, Dev/Test y una instancia Single-AZ](capturas/01-motor-postgresql.webp)

### 2. Configuramos la versión y las credenciales

Elegimos PostgreSQL 18.1-R1 y llamamos users-api-db a la instancia. Con Self managed definimos la contraseña del usuario postgres que utilizaría la API para conectarse.

![Versión del motor, identificador de instancia y autenticación por contraseña](capturas/02-instancia-rds.webp)

### 3. Asignamos los recursos

Seleccionamos la clase db.t3.micro permitida en el laboratorio y 20 GiB de almacenamiento SSD gp3. Dejamos desactivado el crecimiento automático del almacenamiento porque solo íbamos a guardar unos pocos usuarios de prueba.

![Instancia db.t3.micro con 20 GiB de almacenamiento gp3](capturas/03-almacenamiento.webp)

### 4. Configuramos la conexión privada

Situamos RDS en la VPC amsa2526-vpc, en la zona us-east-1a. Seleccionamos el grupo de subredes amsa2526-dbsubnetgroup y el grupo de seguridad amsa2526-DBSecurityGroup del laboratorio. Dejamos Public access en No para que la API se conectara por la red privada al puerto TCP 5432.

![Configuración de VPC, subredes, acceso privado, grupo de seguridad y puerto 5432](capturas/04-red-privada.webp)

### 5. Activamos los registros de PostgreSQL

Seleccionamos Database Insights Standard y dejamos desactivada la monitorización avanzada. Activamos la exportación de los registros de PostgreSQL a CloudWatch Logs para poder investigar errores del motor por separado de los mensajes de FastAPI.

![Exportación de PostgreSQL log a CloudWatch Logs](capturas/05-registros-postgresql.png)

### 6. Creamos la base de datos inicial

Indicamos userdb como base de datos inicial y activamos el cifrado con la clave predeterminada de RDS. Prescindimos de las copias automáticas porque los datos de prueba eran temporales. Dejamos desactivada la protección contra borrado para facilitar la eliminación de la instancia al terminar el laboratorio.

![Nombre inicial userdb y cifrado con la clave de RDS](capturas/06-base-inicial.png)

### 7. Comprobamos la disponibilidad

Esperamos a que users-api-db apareciera en estado Available Antes de actualizar ECS comprobamos que RDS mostraba PostgreSQL, la clase db.t3.micro y la zona us-east-1a.

![Instancia de PostgreSQL disponible en la consola de RDS](capturas/07-rds-disponible.webp)


## Conexión del servicio de ECS a RDS

### 8. Obtuvimos la dirección de conexión

En Connectivity & security localizamos el nombre DNS de la instancia y revisamos la regla de entrada del grupo de seguridad. Usamos el nombre DNS como DB_HOST y configuramos el puerto por separado.

![Datos de conexión de la instancia y regla de entrada asociada a un grupo de seguridad](capturas/08-conexion-rds.webp)

### 9. Creamos la segunda revisión de la tarea

En users-api-task:2 mantuvimos la imagen de la PRAC-4.3 y añadimos seis variables de entorno al contenedor. Al arrancar con PROD=true, la aplicación utiliza el controlador de PostgreSQL y lee los datos de conexión de las otras cinco variables.

Variable | Valor

PROD | true
DB_HOST | users-api-db
DB_PORT | 5432
DB_NAME | userdb
DB_USER | postgres
DB_PASSWORD | Una_contraseña 

![ECS confirma la creación de users-api-task:2](capturas/09-revision-ecs.png)

### 10. Actualizamos el servicio existente

En Update ** seleccionamos la revisión 2 de users-api-task y mantuvimos una tarea deseada. ECS sustituyó la tarea de users-api-service para aplicar la configuración de PostgreSQL.

![Actualización de users-api-service con la segunda revisión y una tarea deseada](capturas/10-despliegue-ecs.webp)


## Comprobaciones

### 11. Verificamos el arranque con PostgreSQL

En los registros de la nueva tarea leímos Using production PostgreSQL database. y Application startup complete. Estos mensajes indican que FastAPI seleccionó PostgreSQL y completó la inicialización de la base de datos.

![Registros de arranque del contenedor con PostgreSQL y Uvicorn en el puerto 8000](capturas/11-inicio-postgresql.webp)

### 12. Probamos la API pública

Abrimos http://<IP-pública-de-la-tarea>:8000/docs y ejecutamos desde Swagger UI las operaciones de creación y consulta de usuarios. En los registros de ECS comprobamos el método, la ruta y el código HTTP de cada respuesta.

![Servicio actualizado y registro de uso de PostgreSQL en la tarea de ECS](capturas/12-registros-ecs.png)
![GET /docs HTTP/1.1 200](capturas/12a-http-docs.png)
![POST /users/ HTTP/1.1 201](capturas/12b-http-post.png)
![GET /users/ HTTP/1.1 200](capturas/12c-http-get.png)


## Resultado

La API permaneció accesible por el puerto 8000 y pudo crear y consultar usuarios con PostgreSQL en RDS. El almacenamiento quedó separado del ciclo de vida de las tareas de ECS. No realizamos una prueba adicional de persistencia tras sustituir una tarea.

En un entorno de producción usaríamos un usuario de aplicación con permisos limitados, gestionaríamos la contraseña con AWS Secrets Manager y activaríamos las copias de seguridad automáticas.