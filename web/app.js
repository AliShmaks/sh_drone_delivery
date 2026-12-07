const RESOURCE_NAME = 'sh_drone_delivery';
const app = document.getElementById('app');

let shop = { fee: 0, products: [] };
let cart = {};
let orders = []; // { id, items, total, status: 'preparing'|'transit'|'delivered'|'collected', createdAt }
let currentScreen = 'shop';
let activeCategory = 'all';
let searchQuery = '';
let activeItem = null;
let itemQty = 1;

const money = (n) => '$' + Number(n).toLocaleString('en-US');
const $ = (id) => document.getElementById(id);

function post(name, data = {}) {
  return fetch(`https://${RESOURCE_NAME}/${name}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data)
  });
}

function imgUrl(p) {
  const file = (p.imageFile && p.imageFile.length) ? p.imageFile : `${p.name}.png`;
  return `nui://ox_inventory/web/images/${file}`;
}

function getProduct(name) { return shop.products.find(p => p.name === name); }

// Category detection — uses p.category if set, otherwise infers from name/label
function categoryOf(p) {
  if (p.category) return p.category;
  const s = ((p.name || '') + ' ' + (p.label || '') + ' ' + (p.description || '')).toLowerCase();
  if (/water|cola|juice|sprunk|drink|coffee|vodka|whiskey|beer/.test(s)) return 'Drinks';
  if (/sandwich|burger|fries|food|beef|cheese|grape/.test(s)) return 'Food';
  if (/bandage|firstaid|medic|bandage|pill|painkill|kit/.test(s)) return 'Medical';
  return 'Utility';
}

const CATEGORY_ICONS = {
  'All': '🛍',
  'Food': '🍔',
  'Drinks': '💧',
  'Medical': '🩹',
  'Utility': '🔧',
};

function getCategories() {
  const cats = new Set();
  shop.products.forEach(p => cats.add(categoryOf(p)));
  return ['All', ...Array.from(cats)];
}

function goTo(screen) {
  document.querySelectorAll('.screen').forEach(s => s.classList.remove('active', 'exit-left'));
  const target = document.querySelector(`.screen[data-screen="${screen}"]`);
  if (target) { target.classList.add('active'); target.scrollTop = 0; }
  currentScreen = screen;
  updateNav();
}

function updateNav() {
  document.querySelectorAll('.nav-btn').forEach(b => {
    b.classList.toggle('active', b.dataset.nav === currentScreen);
  });
}

function rollNumber(el, target) {
  if (!el) return;
  const start = parseInt(el.textContent.replace(/\D/g, '')) || 0;
  const end = parseInt(String(target).replace(/\D/g, '')) || 0;
  if (start === end) { el.textContent = money(target); return; }
  const dur = 400, t0 = performance.now();
  function step(t) {
    const p = Math.min((t - t0) / dur, 1);
    const eased = 1 - Math.pow(1 - p, 3);
    const v = Math.round(start + (end - start) * eased);
    el.textContent = money(v);
    if (p < 1) requestAnimationFrame(step);
  }
  requestAnimationFrame(step);
}

let toastTimer = null;
function toast(msg, type = 'info') {
  const el = $('toast');
  if (!el) return;
  el.textContent = msg;
  el.className = `toast show ${type}`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove('show'), 2000);
}


function showShelterWarning() {
  let banner = document.getElementById('shelter-banner');
  if (!banner) {
    banner = document.createElement('div');
    banner.id = 'shelter-banner';
    banner.className = 'shelter-banner';
    banner.innerHTML = `
      <div class="shelter-banner-icon">⚠</div>
      <div class="shelter-banner-text">
        <strong>You are under a roof</strong>
        <span>Step outside under open sky to receive a drone delivery.</span>
      </div>
      <button class="shelter-banner-close" onclick="this.parentElement.classList.remove('show')">×</button>
    `;
    const cartContent = document.querySelector('.screen-cart .screen-content');
    if (cartContent) cartContent.insertBefore(banner, cartContent.firstChild);
  }
  banner.classList.add('show');
  clearTimeout(banner._timer);
  banner._timer = setTimeout(() => banner.classList.remove('show'), 5000);
}

function flyToCart(name, sourceEl) {
  if (!sourceEl) return;
  const cartBtn = $('top-cart-btn');
  if (!cartBtn) return;
  const from = sourceEl.getBoundingClientRect();
  const to = cartBtn.getBoundingClientRect();
  const fly = $('fly-icon');
  const p = getProduct(name);
  if (!p || !fly) return;
  fly.innerHTML = `<img src="${imgUrl(p)}" alt="">`;
  fly.style.left = (from.left + from.width / 2 - 20) + 'px';
  fly.style.top = (from.top + from.height / 2 - 20) + 'px';
  fly.style.opacity = '1';
  fly.classList.remove('hidden');
  requestAnimationFrame(() => {
    fly.style.left = (to.left + to.width / 2 - 20) + 'px';
    fly.style.top = (to.top + to.height / 2 - 20) + 'px';
    fly.style.transform = 'scale(0.3)';
    fly.style.opacity = '0.3';
  });
  setTimeout(() => {
    fly.classList.add('hidden');
    fly.style.transform = '';
    fly.style.opacity = '';
    const b = $('cart-badge');
    if (b) { b.classList.add('pop'); setTimeout(() => b.classList.remove('pop'), 500); }
  }, 650);
}

/* CATEGORY CHIPS */
function renderCategories() {
  const chipsEl = $('cat-chips');
  if (!chipsEl) return;
  const cats = getCategories();
  chipsEl.innerHTML = '';
  cats.forEach(cat => {
    const chip = document.createElement('button');
    chip.className = `chip${activeCategory === cat ? ' active' : ''}`;
    const icon = CATEGORY_ICONS[cat] || '📦';
    chip.innerHTML = `<span class="cat-icon">${icon}</span><span>${cat === 'All' ? 'All items' : cat}</span>`;
    chip.onclick = () => { activeCategory = cat; renderCategories(); renderProducts(); };
    chipsEl.appendChild(chip);
  });
}

/* PRODUCTS */
function buildActionHtml(name, qty) {
  if (qty === 0) return `<button class="add-btn" data-action="add" data-name="${name}">+</button>`;
  return `<div class="qty-pill">
    <button data-action="minus" data-name="${name}">−</button>
    <span>${qty}</span>
    <button data-action="plus" data-name="${name}">+</button>
  </div>`;
}

function renderProducts() {
  const productsEl = $('products');
  if (!productsEl) return;
  let filtered = shop.products;
  if (activeCategory !== 'all' && activeCategory !== 'All') {
    filtered = filtered.filter(p => categoryOf(p) === activeCategory);
  }
  if (searchQuery.trim()) {
    const q = searchQuery.toLowerCase();
    filtered = filtered.filter(p =>
      p.label.toLowerCase().includes(q) || (p.description || '').toLowerCase().includes(q)
    );
  }
  productsEl.innerHTML = '';
  const shopEmpty = $('shop-empty');
  if (filtered.length === 0) {
    if (shopEmpty) shopEmpty.classList.remove('hidden');
    return;
  }
  if (shopEmpty) shopEmpty.classList.add('hidden');

  filtered.forEach(p => {
    const qty = cart[p.name] || 0;
    const src = imgUrl(p);
    const card = document.createElement('article');
    card.className = 'product-card';
    card.dataset.name = p.name;
    card.innerHTML = `
      <div class="product-img-wrap">
        <img class="product-img" src="${src}" alt="${p.label}"
             onerror="this.style.display='none'; this.nextElementSibling.style.display='flex'">
        <div class="product-img-fallback" style="display:none">📦</div>
      </div>
      <h4 class="product-name">${p.label}</h4>
      <p class="product-desc">${p.description || ''}</p>
      <div class="product-bottom">
        <span class="product-price">${money(p.price)}</span>
        <div class="product-action">${buildActionHtml(p.name, qty)}</div>
      </div>`;
    card.addEventListener('click', (e) => {
      if (e.target.closest('button')) return;
      openItem(p);
    });
    productsEl.appendChild(card);
  });
}

function updateCardAction(name) {
  const productsEl = $('products');
  if (!productsEl) return;
  const card = productsEl.querySelector(`.product-card[data-name="${name}"]`);
  if (!card) return;
  const qty = cart[name] || 0;
  const actionEl = card.querySelector('.product-action');
  if (actionEl) actionEl.innerHTML = buildActionHtml(name, qty);
}

function addToCart(name, amount = 1, sourceEl = null) {
  const prev = cart[name] || 0;
  const next = prev + amount;
  if (next <= 0) delete cart[name]; else cart[name] = next;
  if (amount > 0 && sourceEl) flyToCart(name, sourceEl);
  updateCardAction(name);
  updateCartUI();
  if (currentScreen === 'cart') renderCart();
}

function updateCartUI() {
  const count = Object.values(cart).reduce((a, b) => a + b, 0);
  const subtotal = Object.entries(cart).reduce((s, [n, q]) => {
    const p = getProduct(n); return s + (p ? p.price * q : 0);
  }, 0);
  const fee = count > 0 ? shop.fee : 0;
  const total = subtotal + fee;

  const sb = $('sticky-bar');
  if (count > 0) {
    if (sb) sb.classList.add('show');
    rollNumber($('sticky-total'), total);
    const b = $('sticky-view-cart'); if (b) b.disabled = false;
  } else {
    if (sb) sb.classList.remove('show');
    const b = $('sticky-view-cart'); if (b) b.disabled = true;
    const st = $('sticky-total'); if (st) st.textContent = money(0);
  }

  const badges = [$('cart-badge'), $('nav-cart-badge')];
  badges.forEach(b => {
    if (!b) return;
    if (count > 0) { b.textContent = count; b.classList.add('show'); }
    else b.classList.remove('show');
  });
}

/* CART */
function renderCart() {
  const cartListEl = $('cart-list');
  if (!cartListEl) return;
  const entries = Object.entries(cart);
  const cartEmpty = $('cart-empty');
  const cartSummary = $('cart-summary');
  const cartSticky = $('cart-sticky');
  if (entries.length === 0) {
    cartListEl.innerHTML = '';
    if (cartEmpty) cartEmpty.classList.remove('hidden');
    if (cartSummary) cartSummary.classList.add('hidden');
    if (cartSticky) cartSticky.classList.remove('show');
    return;
  }
  if (cartEmpty) cartEmpty.classList.add('hidden');
  if (cartSummary) cartSummary.classList.remove('hidden');
  if (cartSticky) cartSticky.classList.add('show');
  cartListEl.innerHTML = '';
  entries.forEach(([name, qty]) => {
    const p = getProduct(name);
    if (!p) return;
    const item = document.createElement('div');
    item.className = 'cart-item';
    item.innerHTML = `
      <div class="cart-item-img"><img src="${imgUrl(p)}" alt=""></div>
      <div class="cart-item-info">
        <div class="cart-item-name">${p.label}</div>
        <div class="cart-item-price">${money(p.price)} × ${qty} = ${money(p.price * qty)}</div>
      </div>
      <div class="qty-stepper">
        <button data-cart="minus" data-name="${name}">−</button>
        <span>${qty}</span>
        <button data-cart="plus" data-name="${name}">+</button>
      </div>`;
    cartListEl.appendChild(item);
  });
  const subtotal = entries.reduce((s, [n, q]) => {
    const p = getProduct(n); return s + (p ? p.price * q : 0);
  }, 0);
  const total = subtotal + shop.fee;
  if ($('sum-subtotal')) $('sum-subtotal').textContent = money(subtotal);
  if ($('sum-fee')) $('sum-fee').textContent = money(shop.fee);
  rollNumber($('sum-total'), total);
  rollNumber($('cart-total'), total);
  const cb = $('checkout-btn'); if (cb) cb.disabled = false;
}

/* ITEM DETAIL */
function openItem(p) {
  activeItem = p;
  itemQty = cart[p.name] || 1;
  if (itemQty < 1) itemQty = 1;

  const img = $('item-img');
  const fb = document.querySelector('.item-img-fallback');
  if (img) {
    img.style.display = ''; if (fb) fb.style.display = 'none';
    img.src = imgUrl(p);
    img.onerror = () => { img.style.display = 'none'; if (fb) fb.style.display = 'flex'; };
  }
  if ($('item-title')) $('item-title').textContent = p.label;
  if ($('item-desc')) $('item-desc').textContent = p.description || 'Delivered fast by drone.';
  if ($('item-qty')) $('item-qty').textContent = itemQty;
  updateItemAddButton();
  goTo('item');
}

function updateItemAddButton() {
  const b = $('item-add');
  if (!b || !activeItem) return;
  const price = activeItem.price * itemQty;
  b.textContent = `Add · ${money(price)}`;
}

/* ORDERS */
function renderOrders() {
  const card = $('order-card');
  const empty = $('orders-empty');
  if (!card || !empty) return;

  if (orders.length === 0) {
    card.style.display = 'none';
    empty.classList.remove('hidden');
    return;
  }
  empty.classList.add('hidden');
  card.style.display = '';

  // Show most recent order
  const o = orders[orders.length - 1];
  if ($('order-id')) $('order-id').textContent = o.id;
  if ($('order-total')) $('order-total').textContent = money(o.total);
  if ($('order-badge')) {
    $('order-badge').textContent = o.status;
    $('order-badge').className = 'order-status-badge ' + o.status;
  }

  // Steps
  const stepMap = { preparing: 0, transit: 1, delivered: 2, collected: 3 };
  const activeIdx = stepMap[o.status] ?? 0;
  document.querySelectorAll('.step').forEach((el, i) => {
    el.classList.toggle('active', i === activeIdx);
    el.classList.toggle('completed', i < activeIdx);
  });

  // Items
  const items = $('order-items');
  if (items && o.items) {
    items.innerHTML = '';
    o.items.forEach(it => {
      const row = document.createElement('div');
      row.className = 'order-item-row';
      row.innerHTML = `<span>${it.label} × ${it.amount}</span><strong>${money(it.amount * (it.price || 0))}</strong>`;
      items.appendChild(row);
    });
  }
}

/* EVENTS */
$('search')?.addEventListener('input', (e) => { searchQuery = e.target.value; renderProducts(); });

$('products')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button');
  if (!btn) return;
  const name = btn.dataset.name, action = btn.dataset.action;
  if (!name || !action) return;
  const card = btn.closest('.product-card');
  if (action === 'add') { addToCart(name, 1, card); toast('Added to cart', 'success'); }
  else if (action === 'plus') addToCart(name, 1);
  else if (action === 'minus') addToCart(name, -1);
});

$('item-back')?.addEventListener('click', () => goTo('shop'));
$('item-qty' + '-plus');
document.querySelector('.screen-item')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button');
  if (!btn) return;
  if (btn.dataset.sheet === 'plus') { itemQty = Math.min(itemQty + 1, 20); }
  else if (btn.dataset.sheet === 'minus') { itemQty = Math.max(itemQty - 1, 1); }
  else if (btn.id === 'item-add') {
    if (activeItem) {
      addToCart(activeItem.name, itemQty);
      toast('Added to cart', 'success');
      goTo('shop');
    }
    return;
  }
  if ($('item-qty')) $('item-qty').textContent = itemQty;
  updateItemAddButton();
});

$('sticky-view-cart')?.addEventListener('click', () => { renderCart(); goTo('cart'); });
$('top-cart-btn')?.addEventListener('click', () => {
  if (Object.keys(cart).length === 0) { toast('Cart is empty', 'error'); return; }
  renderCart(); goTo('cart');
});
$('back-cart')?.addEventListener('click', () => goTo('shop'));
$('cart-empty-back')?.addEventListener('click', () => goTo('shop'));
$('orders-empty-back')?.addEventListener('click', () => goTo('shop'));
$('clear-cart')?.addEventListener('click', () => {
  if (Object.keys(cart).length === 0) return;
  cart = {}; updateCartUI(); renderProducts(); renderCart(); toast('Cart cleared', 'info');
});

$('cart-list')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button');
  if (!btn) return;
  const name = btn.dataset.name, action = btn.dataset.cart;
  if (!name || !action) return;
  addToCart(name, action === 'plus' ? 1 : -1);
});

$('checkout-btn')?.addEventListener('click', async () => {
  if (Object.keys(cart).length === 0) return;

  const btn = $('checkout-btn');
  btn.disabled = true;

  // Step 1: ask Lua if player is under open sky
  let canOrder = false;
  try {
    const checkRes = await post('canOrder');
    const checkData = await checkRes.json();
    canOrder = !!(checkData && checkData.ok);
  } catch (e) {
    canOrder = false;
  }

  if (!canOrder) {
    showShelterWarning();
    btn.disabled = false;
    return;
  }

  // Step 2: proceed with the order
  const items = Object.entries(cart).map(([name, qty]) => {
    const p = getProduct(name);
    return { name, label: p ? p.label : name, amount: qty, price: p ? p.price : 0 };
  });
  const subtotal = items.reduce((s, i) => s + i.price * i.amount, 0);
  const total = subtotal + shop.fee;
  if ($('confirm-total')) $('confirm-total').textContent = money(total);

  const orderId = Date.now();
  orders.push({ id: orderId, items, total, status: 'preparing', createdAt: Date.now() });

  post('order', { cart: { ...cart } }).then(() => {
    cart = {}; updateCartUI(); renderProducts(); renderCart();
    setTimeout(() => { const o = orders.find(x => x.id === orderId); if (o) { o.status = 'transit'; renderOrders(); } }, 4000);
    setTimeout(() => { const o = orders.find(x => x.id === orderId); if (o) { o.status = 'delivered'; renderOrders(); } }, 12000);
    goTo('confirm');
  }).catch(() => {
    toast('Order failed. Try again.', 'error');
    btn.disabled = false;
  });
});

$('confirm-done')?.addEventListener('click', () => goTo('shop'));
$('confirm-track')?.addEventListener('click', () => { renderOrders(); goTo('orders'); });

/* NAV */
document.querySelectorAll('.nav-btn').forEach(btn => {
  btn.addEventListener('click', () => {
    const nav = btn.dataset.nav;
    if (nav === 'cart') {
      if (Object.keys(cart).length === 0) { toast('Cart is empty', 'error'); return; }
      renderCart();
    } else if (nav === 'orders') {
      renderOrders();
    }
    goTo(nav);
  });
});

function closeShop() {
  if (app) app.classList.add('hidden');
  post('close');
}

document.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape') return;
  if (currentScreen === 'item') { goTo('shop'); return; }
  if (currentScreen === 'cart' || currentScreen === 'orders' || currentScreen === 'confirm') { goTo('shop'); return; }
  if (app && !app.classList.contains('hidden')) closeShop();
});

function openShop(shopData) {
  shop = shopData || shop;
  cart = {}; activeCategory = 'All'; searchQuery = '';
  if ($('search')) $('search').value = '';
  if ($('skeleton')) $('skeleton').classList.add('hidden');
  if (app) app.classList.remove('hidden');
  renderCategories(); renderProducts(); updateCartUI(); renderOrders();
  goTo('shop');
}

window.addEventListener('message', (e) => {
  if (e.data.action === 'open') openShop(e.data.shop);
});

(async function init() {
  if ($('skeleton')) $('skeleton').classList.remove('hidden');
  if (app) app.classList.remove('hidden');
  try {
    const res = await post('getShopData');
    const data = await res.json();
    if (data && data.products) openShop(data);
  } catch (e) {
    if ($('skeleton')) $('skeleton').classList.add('hidden');
  }
})();