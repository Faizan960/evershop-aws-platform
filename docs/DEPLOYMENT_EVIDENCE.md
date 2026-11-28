# Deployment & Acceptance Test Evidence (2026-11-28)

## 1. Task 1 — MySQL IAM Auth & Bootstrap
- `evershop-mysql-lab` (`8.4.13`, `db.t4g.micro`, Single-AZ, encrypted, 7-day Secrets Manager rotation `LastRotatedDate: 2026-11-28T12:23:41+05:30`).
- `evershop_app@%` verified via live Lambda smoke test (`TLS_AES_256_GCM_SHA384`, DML-only grants); temporary smoke-test resources destroyed.

## 2. Task 2 — Official EverShop v2.4.0, PostgreSQL 15 & Native ECS Blue/Green
- **CodeBuild (`evershop-aws-platform-build`):**
  - Build 1 (`c288db9`): `SUCCEEDED` (`sha256:ed51f73267cda584a4d7c669c30288b6fb4a24440653110cb22939b385209ed7`).
  - Build 2 (`f9db24f`, with `NODE_EXTRA_CA_CERTS=/app/ap-south-1-bundle.pem`): `SUCCEEDED` (`sha256:a20f003e162a0fe8ba247a842d9e30450efd42755d3ddbcfc9b10dafc821e512`).
- **ECS Service (`evershop-aws-platform-service`):**
  - `Status: ACTIVE`, `Desired: 1`, `Running: 1`, `Controller: ECS`, `Strategy: BLUE_GREEN`.
  - `evershop-aws-platform-tg-green`: `i-08584d0b7a7d1baf5:32781` -> **`healthy`**.
  - ALB Listener Rule `100` shifted: `tg-blue: Weight 0`, **`tg-green: Weight 100`**.
- **Live EverShop Storefront (`http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com`):**
  - `GET /` -> **`HTTP 200`** (`252209` bytes, `<title>EverShop</title>`).
  - `GET /cart` -> **`HTTP 200`** (`254919` bytes).
  - `GET /account/login` -> **`HTTP 200`** (`264156` bytes).
- **CodePipeline / CodeConnections:** `list-pipelines: []`, `list-connections: []` (`PENDING USER INPUT`).

## 3. Task 3 — S3 Presigned PUT/GET, Lifecycle, Inventory & Binary WebP
- **Presigned PUT:** `HTTP 200` (`head-object`: `ContentLength: 16`, `SSE: AES256`), test object deleted.
- **Presigned GET:** `HTTP 200` (`presign-payload`), test object deleted.
- **Binary WebP (`evershop-aws-platform-image-processor`):** `HTTP 200`, `ContentType: image/webp`, `132` bytes, `RIFF...WEBP`.
- **Malware Scanner:** Pattern-based quarantine verified (`infected-test.txt` -> `quarantine/`); no genuine ClamAV `.cvd` signatures deployed (`PARTIAL`).

## 4. Task 4 — ASG Instance Termination & Controlled AZ Evacuation
- **Instance Termination:** `i-013fbdb3228baf69f` (`ap-south-1b`) replaced by `i-01a31a173f739436a` (`c7i-flex.large`, `ap-south-1b`) in **125s**.
- **AZ Evacuation (`ap-south-1b` -> `ap-south-1a`):** Restricted ASG to `subnet-0e927ea5908a22cd0`; `i-08584d0b7a7d1baf5` (`c7i-flex.large`, `ap-south-1a`, `InService`, `Healthy`) launched and registered in ECS; `i-01a31a173f739436a` terminated; two-AZ subnets restored afterward.

## 5. Task 5 & 6 — Regional WAFv2 & CloudFront
- **Regional WAFv2:** `/?q=<script>alert(1)</script>` blocked with **`HTTP 403`**.
- **CloudFront (`E23TTXI4T59SLF` / `d2jgr77l1nhmsi.cloudfront.net`):**
  - `X-Cache: Miss from cloudfront` (Req 1) -> `X-Cache: Hit from cloudfront` (Req 12), `Cache-Control: public, max-age=86400`, `Strict-Transport-Security: max-age=31536000; includeSubDomains`.
  - Direct S3 `HTTP 403`, `/.env` `HTTP 403`, Valid Signed URL `HTTP 200`, Expired/Unsigned `HTTP 403`.
  - `AWS/CloudFront` `Requests`: `Sum: 5.0` and `Sum: 12.0`. `CacheHitRate`: `Datapoints: []`.

## 6. Storefront Repair, S3 Seeding & Browser Acceptance (2026-11-28)
- **Root Cause Fixed:** PostgreSQL `evershop` was unseeded (`0` products/categories/collections/CMS pages) and `@evershop/s3_file_storage` generated direct private S3 URLs blocked by `BlockPublicAccess`.
- **Resolution:** Built `bdb8537` (`@evershop/evershop` `2.4.0` + `@evershop/s3_file_storage` `2.1.1`), added `app_s3_images` IAM policy, ran `npx evershop seed --all` (uploaded 15 catalog images to private S3), and pointed seeded `product_image` URLs to CloudFront OAC (`d2jgr77l1nhmsi.cloudfront.net`).
- **Playwright Edge Verification:**
  - `before.png`: `0` images, blank main body (`© 2026 EverShop · Powered by EverShop`).
  - `after.png`: `8/8` homepage product images loaded (`complete && naturalWidth > 0`), `0` non-favicon failed responses (`BAD_RESPONSES: 0`), `PDP`, `/accessories`, `/search?keyword=Thermos`, `/account/login`, `/checkout`, `/admin/login` all `HTTP 200`.

## 7. Add-to-Cart Repair, EVERSHOP_HOME_URL & Full Playwright Acceptance (2026-11-28)

### Root Cause: Cart API pointed to `http://localhost:3000`
EverShop `getBaseUrl()` defaulted to `http://localhost:3000` because neither `EVERSHOP_HOME_URL` nor `shop.homeUrl` was configured in the ECS task definition. As a result, `addToCartUrl` returned by GraphQL was `http://localhost:3000/api/cart/mine/items` — unreachable from the browser — causing every Add to Cart POST to fail silently.

### Fix Applied
- Added `EVERSHOP_HOME_URL=http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com` env var in `infrastructure/terraform/modules/ecr_ecs/main.tf`, propagated via new `alb_dns_name` input in `stacks.tf`.
- Registered `evershop-aws-platform-app:7` task definition (same image `bdb8537`, new env var).
- Updated ECS service from rev 6 -> rev 7; ALB registered rev 7 task at `21:00:27 IST`; rev 6 drained (0 desired, 0 running).
- Added `application/evershop/public/favicon.ico` (32x32 ICO) — serving after Docker build `75066c1`.
- `terraform validate` passed; `npm test` 2/2 passed. Committed `75066c1`.

### Playwright Acceptance — Prod (11/12 checks, 2026-11-28 21:03 IST)
| Check | Result | Evidence |
| :--- | :--- | :--- |
| Homepage products visible | **PASS** | 16 product links |
| `/favicon.ico` HTTP 200 | **PENDING** | 404 (image predates commit; build in-flight) |
| Category `/accessories` | **PASS** | 45 product cards |
| PDP variant click sets `?color=` in URL | **PASS** | URL = `...?color=1` after clicking Black |
| Add to Cart - no variant error | **PASS** | 1 API call, no error |
| Cart has item after Add to Cart | **PASS** | `cart_item_count: 1` |
| Cart persists on reload | **PASS** | `true` |
| Nav cart badge shows count | **PASS** | `"1"` |
| Checkout page loads | **PASS** | HTTP 200, content present |
| Account login form | **PASS** | Form, email input, error on bad creds |
| Admin login form | **PASS** | `/admin/login` 200, form present |
| CloudFront product image | **PASS** | HTTP 200 |

Screenshots captured: `homepage.png`, `pdp_after_add_to_cart.png`, `cart.png`, `prod_login.png`.
