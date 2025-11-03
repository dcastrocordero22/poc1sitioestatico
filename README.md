# POC Galería de Arte - Infraestructura como Código (IaC)

## 📋 Descripción del Proyecto

Este proyecto implementa una **Prueba de Concepto (POC)** de una galería de arte utilizando **Terraform** para provisionar infraestructura en AWS. El sitio estático se almacena en **Amazon S3** y se distribuye globalmente a través de **CloudFront CDN**, garantizando seguridad y alto rendimiento.

### Objetivos Académicos

- Aprender Infrastructure as Code (IaC) con Terraform
- Comprender la arquitectura de AWS para sitios estáticos
- Implementar buenas prácticas de seguridad con S3 y CloudFront
- Manejar control de acceso con OAC (Origin Access Control)
- Configurar distribución global de contenido con CDN

---

## 🏗️ Arquitectura

```
┌─────────────────────────────────────────────────────┐
│         Usuario en Internet                          │
│         (Cualquier navegador)                        │
└──────────────────┬──────────────────────────────────┘
                   │ HTTPS (redirect)
                   ▼
┌─────────────────────────────────────────────────────┐
│     CloudFront CDN (Distribución Global)            │
│  - Cache de contenido                               │
│  - Compresión automática                            │
│  - SSL/TLS gratuito                                 │
│  - Manejo de errores personalizados                 │
└──────────────────┬──────────────────────────────────┘
                   │ OAC (Origin Access Control)
                   ▼
┌─────────────────────────────────────────────────────┐
│     Amazon S3 (Almacenamiento Privado)              │
│  - Bucket: poc-galeria-arte                         │
│  - Acceso bloqueado (solo CloudFront)               │
│  - Archivos HTML, CSS, JS, imágenes                │
└─────────────────────────────────────────────────────┘
```

---

## 📁 Estructura de Carpetas

```
poc-galeria-terraform/
├── main.tf                 # Configuración principal de Terraform
├── README.md              # Este archivo
├── public/                # Carpeta con archivos del sitio
│   ├── index.html         # Página principal
│   ├── 404.html          # Página de error (no encontrado)
│   ├── 403.html          # Página de error (acceso denegado)
│   ├── 500.html          # Página de error (servidor)
│   ├── 503.html          # Página de error (servicio no disponible)
│   ├── style.css         # Estilos
│   ├── script.js         # Scripts JavaScript
│   └── images/           # Carpeta de imágenes
│       └── logo.png
└── .terraform/           # Archivos generados por Terraform (no tocar)
```

---

## 🚀 Requisitos Previos

### Software Requerido

- **Terraform** (v1.0 o superior)
  - Descargar: https://www.terraform.io/downloads
  
- **AWS CLI** (v2 o superior)
  - Descargar: https://aws.amazon.com/cli/
  - Configuración: `aws configure`

- **Cuenta de AWS**
  - Con credenciales IAM configuradas
  - Usuario con permisos para S3, CloudFront, IAM

### Credenciales de AWS

Antes de ejecutar Terraform, configura AWS CLI:

```bash
aws configure
```

Te pedirá:
- **AWS Access Key ID**: Tu clave de acceso
- **AWS Secret Access Key**: Tu clave secreta
- **Default region**: `us-east-1`
- **Default output format**: `json`

Verifica que funciona:
```bash
aws s3 ls
```

---

## 📦 Recursos Creados

### 1. **Amazon S3 Bucket** (`aws_s3_bucket`)
- **Nombre**: `poc-galeria-arte`
- **Propósito**: Almacenamiento de archivos estáticos
- **Seguridad**: Acceso público bloqueado
- **Solo accesible desde**: CloudFront (vía OAC)

### 2. **S3 Public Access Block** (`aws_s3_bucket_public_access_block`)
- Bloquea ACLs públicas
- Bloquea políticas públicas
- Ignora ACLs públicas existentes
- Restringe acceso a buckets públicos

### 3. **S3 Bucket Policy** (`aws_s3_bucket_policy`)
- Permite solo a CloudFront leer archivos
- Usa OAC para verificar la solicitud
- Protege contra acceso directo al bucket

### 4. **S3 Objects Upload** (`aws_s3_object`)
- Sube automáticamente archivos de la carpeta `public/`
- Detecta cambios usando `filemd5` (hash)
- Asigna tipos MIME correctos (HTML, CSS, JS, PNG, etc.)
- Mantiene estructura de carpetas

### 5. **CloudFront Origin Access Control** (`aws_cloudfront_origin_access_control`)
- Mecanismo seguro de autenticación
- Reemplaza el antiguo OAI (Origin Identity Access)
- Usa Signature Version 4
- Valida cada solicitud con firma criptográfica

### 6. **CloudFront Distribution** (`aws_cloudfront_distribution`)
- **Dominio**: `*.cloudfront.net`
- **Certificado**: SSL/TLS gratuito
- **Caché**: 1 hora por defecto
- **Compresión**: Automática
- **Página por defecto**: `index.html`
- **Páginas de error personalizadas**: 404, 403, 500, 503

---

## 🛠️ Comandos Principales

### Inicializar Terraform
Descarga providers y prepara el entorno:

```bash
terraform init
```

### Ver el plan (sin hacer cambios)
Muestra qué recursos se crearán:

```bash
terraform plan
```

### Aplicar cambios (crear recursos)
Crea todos los recursos en AWS:

```bash
terraform apply
```

Confirmará: `Do you want to perform these actions? (yes/no)`
Escribe `yes` y presiona Enter.

### Destruir recursos (eliminar todo)
⚠️ **Cuidado**: Elimina todos los recursos creados:

```bash
terraform destroy
```

### Ver outputs (resultados)
Muestra URLs y IDs después de crear:

```bash
terraform output
```

---

## 📤 Desplegar tu Sitio

### Paso 1: Preparar archivos locales
Coloca tus archivos en la carpeta `public/`:

```
public/
├── index.html          # Página principal
├── style.css          # Estilos
├── script.js          # Scripts
├── 404.html           # Error 404
├── 403.html           # Error 403
├── 500.html           # Error 500
├── 503.html           # Error 503
└── images/
    └── logo.png
```

### Paso 2: Crear recursos
```bash
terraform init
terraform apply
```

### Paso 3: Acceder al sitio
Después de que termine, verás:

```
Outputs:

cloudfront_domain = "d111111abcdef8.cloudfront.net"
cloudfront_distribution_id = "E1EXAMPLE"
s3_bucket_arn = "arn:aws:s3:::poc-galeria-arte"
s3_bucket_name = "poc-galeria-arte"
```

Accede a: `https://d111111abcdef8.cloudfront.net`

---

## 🔄 Actualizar Contenido

Si cambias archivos en `public/`:

```bash
terraform apply
```

Terraform detecta cambios (usando `filemd5`) y sube solo los archivos modificados.

**Nota**: Puede tardar 5-15 minutos en propagarse globalmente.

### Limpiar caché de CloudFront
Si necesitas actualizar inmediatamente:

```bash
aws cloudfront create-invalidation \
  --distribution-id E1EXAMPLE \
  --paths "/*"
```

Reemplaza `E1EXAMPLE` con tu `cloudfront_distribution_id`.

---

## 🧪 Simular Errores

### Error 404 (Página no encontrada)
```
https://d111111abcdef8.cloudfront.net/archivo-inexistente.html
```
Verás tu página `404.html`

### Error 403 (Acceso denegado)
Modifica la política S3 para denegar un archivo y accede a él.

---

## 🔒 Seguridad

### Buenas Prácticas Implementadas

✅ **S3 Privado**: Acceso público completamente bloqueado
✅ **OAC**: CloudFront se autentica con S3 usando firma criptográfica
✅ **HTTPS Obligatorio**: Redirige HTTP a HTTPS
✅ **Política de Bucket**: Solo CloudFront puede leer archivos
✅ **Caché**: Reduce carga en origen
✅ **Compresión**: Archivos comprimidos automáticamente
✅ **Errores Personalizados**: No expone estructura de servidores

### Qué NO hace este proyecto
❌ No expone credenciales de AWS
❌ No usa dominios personalizados (solo *.cloudfront.net)
❌ No incluye certificados SSL propios
❌ No usa WAF (Web Application Firewall)

---

## 📊 Costos Estimados (AWS Free Tier)

| Servicio | Límite Gratis | Costo si supera |
|----------|---------------|-----------------|
| S3 | 5 GB/mes | $0.023/GB |
| CloudFront | 50 GB/mes | $0.085/GB |
| Solicitudes | 1M/mes GET | $0.0075 por 10k |

**Total para POC**: ~$0-1/mes (con free tier)

---

## 🐛 Solución de Problemas

### Error: "InvalidAccessKeyId"
**Solución**: Reconfigura AWS CLI
```bash
aws configure
```

### Error: "Bucket name already exists"
**Solución**: Cambia el nombre del bucket en `main.tf`
```hcl
bucket = "poc-galeria-arte-TUAPELLIDO"
```

### Sitio sigue mostrando contenido viejo
**Solución**: Limpiar caché
```bash
aws cloudfront create-invalidation \
  --distribution-id <tu-id> \
  --paths "/*"
```

### CloudFront tardó mucho en crearse
**Normal**: CloudFront tarda 5-15 minutos. Es esperado.

---

## 📚 Recursos Educativos

- **Terraform Docs**: https://registry.terraform.io/providers/hashicorp/aws/latest
- **AWS S3**: https://docs.aws.amazon.com/s3/
- **CloudFront**: https://docs.aws.amazon.com/cloudfront/
- **OAC**: https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html

---

## 👤 Autor

**User Group San Jose Costa Rica**  
Proyecto académico de Infrastructure as Code con Terraform y AWS 

---

## 📝 Notas

- Este es un proyecto POC (Proof of Concept)
- Ideal para aprender Terraform y AWS
- No recomendado para producción sin mejoras adicionales
- Costo mensual es mínimo con AWS Free Tier

---

## ✅ Checklist de Despliegue

- [ ] Terraform instalado
- [ ] AWS CLI configurado (`aws configure`)
- [ ] Archivos en carpeta `public/`
- [ ] `terraform init` ejecutado
- [ ] `terraform plan` revisado
- [ ] `terraform apply` confirmado
- [ ] Outputs mostrados en terminal
- [ ] Sitio accesible en CloudFront
- [ ] Páginas de error funcionan

---

**Última actualización**: 2025  
**Versión**: 1.0  
**Estado**: POC Funcional