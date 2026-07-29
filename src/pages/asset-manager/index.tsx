/* eslint-disable */
import React, { useState, useEffect, useMemo, useCallback } from 'react'
import Head from 'next/head'
import { NextPage } from 'next'

// ─────────────────────────────────────────────────────────────
// TYPES
// ─────────────────────────────────────────────────────────────
type Category = 'gold' | 'cash' | 'savings' | 'stocks' | 'funds' | 'crypto'
type Screen = 'overview' | 'assets' | 'settings' | 'add' | 'edit'

interface Asset {
  id: string
  category: Category
  name: string
  notes: string
  costVND: number
  valueVND: number
  createdAt: string
  // Gold
  goldQty?: number
  goldUnit?: string
  goldBuyPrice?: number
  goldCurrentPrice?: number
  // Cash
  cashCurrency?: string
  cashAmount?: number
  cashRate?: number
  // Savings
  savingsBank?: string
  savingsAmount?: number
  savingsRate?: number
  savingsStart?: string
  savingsMaturity?: string
  // Stocks
  stockTicker?: string
  stockShares?: number
  stockAvgPrice?: number
  stockCurrentPrice?: number
  // Funds
  fundCode?: string
  fundUnits?: number
  fundBuyNAV?: number
  fundCurrentNAV?: number
  // Crypto
  cryptoSymbol?: string
  cryptoQty?: number
  cryptoBuyPrice?: number
  cryptoCurrentPrice?: number
  cryptoCurrency?: string
  cryptoUsdRate?: number
}

type FormData = Omit<Asset, 'id' | 'createdAt' | 'costVND' | 'valueVND'>

// ─────────────────────────────────────────────────────────────
// CONFIG
// ─────────────────────────────────────────────────────────────
const CAT_INFO: Record<Category, { label: string; icon: string; color: string; lightBg: string }> = {
  gold:    { label: 'Vàng',           icon: '🥇', color: '#D4900A', lightBg: '#FFF8E6' },
  cash:    { label: 'Tiền mặt',       icon: '💵', color: '#1B8C3E', lightBg: '#EDFFF3' },
  savings: { label: 'Tiết kiệm',      icon: '🏦', color: '#0062CC', lightBg: '#E5F2FF' },
  stocks:  { label: 'Cổ phiếu',       icon: '📈', color: '#CC2A1A', lightBg: '#FFE9E8' },
  funds:   { label: 'Chứng chỉ quỹ',  icon: '📊', color: '#7B2FBE', lightBg: '#F5E8FF' },
  crypto:  { label: 'Crypto',          icon: '₿',  color: '#B85A00', lightBg: '#FFF3E0' },
}

const ALL_CATS: Category[] = ['gold', 'cash', 'savings', 'stocks', 'funds', 'crypto']
const STORAGE_KEY = 'ql_tai_san_v1'

// ─────────────────────────────────────────────────────────────
// UTILS
// ─────────────────────────────────────────────────────────────
const uid = () => `${Date.now().toString(36)}-${Math.random().toString(36).slice(2)}`

const fmtVND = (n: number): string => {
  const abs = Math.abs(n)
  const sign = n < 0 ? '-' : ''
  if (abs >= 1e9) return `${sign}${(abs / 1e9).toFixed(2)} tỷ`
  if (abs >= 1e6) return `${sign}${(abs / 1e6).toFixed(1)} tr`
  if (abs >= 1e3) return `${sign}${(abs / 1e3).toFixed(0)}K`
  return `${sign}${abs.toFixed(0)} ₫`
}

const fmtFull = (n: number): string =>
  new Intl.NumberFormat('vi-VN').format(Math.round(n)) + ' ₫'

const loadData = (): Asset[] => {
  if (typeof window === 'undefined') return []
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    return raw ? JSON.parse(raw) : []
  } catch { return [] }
}

const persist = (assets: Asset[]) => {
  if (typeof window !== 'undefined')
    localStorage.setItem(STORAGE_KEY, JSON.stringify(assets))
}

const computeValues = (f: FormData): { costVND: number; valueVND: number } => {
  switch (f.category) {
    case 'gold': {
      const q = Number(f.goldQty) || 0
      const b = Number(f.goldBuyPrice) || 0
      const c = Number(f.goldCurrentPrice) || 0
      return { costVND: q * b, valueVND: q * c }
    }
    case 'cash': {
      const amt = Number(f.cashAmount) || 0
      const rate = f.cashCurrency === 'VND' ? 1 : (Number(f.cashRate) || 1)
      return { costVND: amt * rate, valueVND: amt * rate }
    }
    case 'savings': {
      const amt = Number(f.savingsAmount) || 0
      if (f.savingsStart && f.savingsMaturity) {
        const d1 = new Date(f.savingsStart).getTime()
        const d2 = new Date(f.savingsMaturity).getTime()
        const days = Math.max(0, (d2 - d1) / 86400000)
        const rate = (Number(f.savingsRate) || 0) / 100
        const interest = amt * rate * (days / 365)
        return { costVND: amt, valueVND: amt + interest }
      }
      return { costVND: amt, valueVND: amt }
    }
    case 'stocks': {
      const shares = Number(f.stockShares) || 0
      const avg = Number(f.stockAvgPrice) || 0
      const cur = Number(f.stockCurrentPrice) || 0
      return { costVND: shares * avg, valueVND: shares * cur }
    }
    case 'funds': {
      const units = Number(f.fundUnits) || 0
      const bNav = Number(f.fundBuyNAV) || 0
      const cNav = Number(f.fundCurrentNAV) || 0
      return { costVND: units * bNav, valueVND: units * cNav }
    }
    case 'crypto': {
      const qty = Number(f.cryptoQty) || 0
      const b = Number(f.cryptoBuyPrice) || 0
      const c = Number(f.cryptoCurrentPrice) || 0
      const rate = f.cryptoCurrency === 'USD' ? (Number(f.cryptoUsdRate) || 25000) : 1
      return { costVND: qty * b * rate, valueVND: qty * c * rate }
    }
    default: return { costVND: 0, valueVND: 0 }
  }
}

// ─────────────────────────────────────────────────────────────
// DONUT CHART
// ─────────────────────────────────────────────────────────────
interface Slice { label: string; value: number; color: string }

const DonutChart: React.FC<{ slices: Slice[]; total: number }> = ({ slices, total }) => {
  const CX = 90, CY = 90, R = 76, IR = 52
  let angle = -Math.PI / 2
  const validSlices = slices.filter(s => s.value > 0)

  const paths = validSlices.map((s) => {
    const frac = s.value / total
    const sweep = frac * 2 * Math.PI
    const a1 = angle, a2 = angle + sweep - 0.005
    angle += sweep

    if (frac > 0.999) {
      return {
        d: `M ${CX} ${CY - R} A ${R} ${R} 0 1 1 ${CX - 0.001} ${CY - R} Z`,
        color: s.color,
      }
    }

    const c1 = Math.cos(a1), s1 = Math.sin(a1)
    const c2 = Math.cos(a2), s2 = Math.sin(a2)
    const large = sweep > Math.PI ? 1 : 0

    return {
      d: [
        `M ${CX + R * c1} ${CY + R * s1}`,
        `A ${R} ${R} 0 ${large} 1 ${CX + R * c2} ${CY + R * s2}`,
        `L ${CX + IR * c2} ${CY + IR * s2}`,
        `A ${IR} ${IR} 0 ${large} 0 ${CX + IR * c1} ${CY + IR * s1}`,
        'Z',
      ].join(' '),
      color: s.color,
    }
  })

  return (
    <svg viewBox="0 0 180 180" width={180} height={180} style={{ flexShrink: 0 }}>
      {paths.map((p, i) => <path key={i} d={p.d} fill={p.color} />)}
      <circle cx={CX} cy={CY} r={IR - 3} fill="white" />
    </svg>
  )
}

// ─────────────────────────────────────────────────────────────
// OVERVIEW SCREEN
// ─────────────────────────────────────────────────────────────
const Overview: React.FC<{ assets: Asset[] }> = ({ assets }) => {
  const totalValue = assets.reduce((s, a) => s + a.valueVND, 0)
  const totalCost = assets.reduce((s, a) => s + a.costVND, 0)
  const profit = totalValue - totalCost
  const profitPct = totalCost > 0 ? (profit / totalCost) * 100 : 0

  const byCat = useMemo(() => {
    const init = Object.fromEntries(ALL_CATS.map(c => [c, { value: 0, cost: 0, count: 0 }])) as Record<Category, { value: number; cost: number; count: number }>
    assets.forEach(a => {
      init[a.category].value += a.valueVND
      init[a.category].cost += a.costVND
      init[a.category].count++
    })
    return init
  }, [assets])

  const slices: Slice[] = ALL_CATS
    .filter(c => byCat[c].value > 0)
    .map(c => ({ label: CAT_INFO[c].label, value: byCat[c].value, color: CAT_INFO[c].color }))

  return (
    <div style={{ paddingBottom: 110 }}>
      {/* Total value card */}
      <div style={{
        margin: '4px 16px 0',
        background: 'linear-gradient(145deg, #1c1c1e 0%, #2d2d30 100%)',
        borderRadius: 22,
        padding: '22px 20px',
        color: 'white',
      }}>
        <div style={{ fontSize: 12, color: '#8e8e93', letterSpacing: 0.5, textTransform: 'uppercase' }}>Tổng giá trị tài sản</div>
        <div style={{ fontSize: 34, fontWeight: 700, letterSpacing: -1, marginTop: 4 }}>
          {fmtVND(totalValue)}
        </div>
        <div style={{ marginTop: 4, fontSize: 12, color: '#48484a' }}>
          {fmtFull(totalValue)}
        </div>
        <div style={{ marginTop: 14, display: 'flex', alignItems: 'center', gap: 12 }}>
          <span style={{
            fontSize: 14, fontWeight: 600,
            color: profit >= 0 ? '#30D158' : '#FF453A',
          }}>
            {profit >= 0 ? '▲ +' : '▼ '}{fmtVND(Math.abs(profit))}
          </span>
          <span style={{
            fontSize: 12, fontWeight: 600,
            background: profit >= 0 ? 'rgba(48,209,88,0.18)' : 'rgba(255,69,58,0.18)',
            color: profit >= 0 ? '#30D158' : '#FF453A',
            padding: '3px 9px', borderRadius: 12,
          }}>
            {profitPct >= 0 ? '+' : ''}{profitPct.toFixed(1)}%
          </span>
        </div>
        <div style={{ marginTop: 6, fontSize: 12, color: '#636366' }}>
          Vốn đầu tư: {fmtVND(totalCost)}
        </div>
      </div>

      {/* Allocation chart */}
      {assets.length > 0 && (
        <div style={{ margin: '14px 16px 0', background: 'white', borderRadius: 18, padding: '16px 16px' }}>
          <div style={{ fontSize: 15, fontWeight: 600, marginBottom: 14, color: '#1c1c1e' }}>Phân bổ danh mục</div>
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            <DonutChart slices={slices} total={totalValue} />
            <div style={{ flex: 1, minWidth: 0 }}>
              {ALL_CATS.filter(c => byCat[c].value > 0).map(c => (
                <div key={c} style={{ display: 'flex', alignItems: 'center', marginBottom: 10, gap: 8 }}>
                  <div style={{
                    width: 10, height: 10, borderRadius: '50%',
                    background: CAT_INFO[c].color, flexShrink: 0,
                  }} />
                  <div style={{ flex: 1, minWidth: 0 }}>
                    <div style={{ fontSize: 12, fontWeight: 600, color: '#1c1c1e', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {CAT_INFO[c].label}
                    </div>
                    <div style={{ fontSize: 11, color: '#8e8e93' }}>
                      {((byCat[c].value / totalValue) * 100).toFixed(1)}%
                    </div>
                  </div>
                  <div style={{ fontSize: 12, fontWeight: 700, color: '#1c1c1e', flexShrink: 0 }}>
                    {fmtVND(byCat[c].value)}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* Category grid */}
      <div style={{ padding: '14px 16px 0' }}>
        <div style={{ fontSize: 15, fontWeight: 600, marginBottom: 12, color: '#1c1c1e' }}>Theo danh mục</div>
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
          {ALL_CATS.map(c => {
            const info = byCat[c]
            const ci = CAT_INFO[c]
            const gain = info.value - info.cost
            return (
              <div key={c} style={{
                background: 'white', borderRadius: 16, padding: '14px',
                position: 'relative', overflow: 'hidden',
              }}>
                <div style={{ position: 'absolute', top: 8, right: 10, fontSize: 32, opacity: 0.12 }}>
                  {ci.icon}
                </div>
                <div style={{
                  width: 38, height: 38, borderRadius: 10,
                  background: ci.lightBg, display: 'flex',
                  alignItems: 'center', justifyContent: 'center',
                  fontSize: 20, marginBottom: 8,
                }}>
                  {ci.icon}
                </div>
                <div style={{ fontSize: 11, color: '#636366' }}>{ci.label}</div>
                <div style={{ fontSize: 15, fontWeight: 700, marginTop: 3, color: '#1c1c1e', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                  {info.value > 0 ? fmtVND(info.value) : '—'}
                </div>
                {info.count > 0 && (
                  <div style={{
                    fontSize: 11, marginTop: 3,
                    color: gain >= 0 ? '#1B8C3E' : '#CC2A1A',
                    fontWeight: 500,
                  }}>
                    {gain >= 0 ? '+' : ''}{fmtVND(gain)}
                  </div>
                )}
                <div style={{ fontSize: 11, color: '#8e8e93', marginTop: 2 }}>
                  {info.count > 0 ? `${info.count} khoản` : 'Chưa có'}
                </div>
              </div>
            )
          })}
        </div>
      </div>
    </div>
  )
}

// ─────────────────────────────────────────────────────────────
// ASSET LIST SCREEN
// ─────────────────────────────────────────────────────────────
const AssetList: React.FC<{
  assets: Asset[]
  onEdit: (a: Asset) => void
  onDelete: (id: string) => void
}> = ({ assets, onEdit, onDelete }) => {
  const [filter, setFilter] = useState<Category | 'all'>('all')
  const [search, setSearch] = useState('')

  const filtered = useMemo(() => {
    let list = filter === 'all' ? assets : assets.filter(a => a.category === filter)
    if (search.trim()) {
      const q = search.toLowerCase()
      list = list.filter(a => a.name.toLowerCase().includes(q) || a.notes.toLowerCase().includes(q))
    }
    return list
  }, [assets, filter, search])

  const grouped = useMemo(() => {
    const g = Object.fromEntries(ALL_CATS.map(c => [c, [] as Asset[]])) as Record<Category, Asset[]>
    filtered.forEach(a => g[a.category].push(a))
    return g
  }, [filtered])

  return (
    <div style={{ paddingBottom: 110 }}>
      {/* Search */}
      <div style={{ padding: '8px 16px 0' }}>
        <div style={{
          background: 'white', borderRadius: 12,
          display: 'flex', alignItems: 'center', gap: 8,
          padding: '8px 12px',
        }}>
          <span style={{ color: '#8e8e93', fontSize: 15 }}>🔍</span>
          <input
            placeholder="Tìm kiếm tài sản..."
            value={search}
            onChange={e => setSearch(e.target.value)}
            style={{
              flex: 1, border: 'none', outline: 'none', fontSize: 14,
              background: 'transparent', color: '#1c1c1e',
            }}
          />
          {search && (
            <button onClick={() => setSearch('')} style={{
              border: 'none', background: 'none', color: '#8e8e93',
              cursor: 'pointer', fontSize: 16, padding: 0,
            }}>✕</button>
          )}
        </div>
      </div>

      {/* Category filter */}
      <div style={{
        display: 'flex', overflowX: 'auto', gap: 8,
        padding: '10px 16px', scrollbarWidth: 'none',
      }}>
        {(['all', ...ALL_CATS] as Array<Category | 'all'>).map(c => {
          const active = filter === c
          const label = c === 'all' ? 'Tất cả' : CAT_INFO[c].label
          return (
            <button key={c} onClick={() => setFilter(c)}
              style={{
                flexShrink: 0, padding: '6px 14px', borderRadius: 20,
                border: 'none', cursor: 'pointer', fontSize: 13,
                fontWeight: active ? 600 : 400,
                background: active ? '#1c1c1e' : 'white',
                color: active ? 'white' : '#3c3c3e',
                transition: 'all 0.2s',
              }}
            >{label}</button>
          )
        })}
      </div>

      {/* Empty state */}
      {assets.length === 0 && (
        <div style={{ textAlign: 'center', padding: '64px 20px', color: '#8e8e93' }}>
          <div style={{ fontSize: 52, marginBottom: 16 }}>💼</div>
          <div style={{ fontSize: 17, fontWeight: 600, color: '#3c3c3e', marginBottom: 8 }}>Chưa có tài sản</div>
          <div style={{ fontSize: 14 }}>Nhấn nút + để thêm tài sản đầu tiên</div>
        </div>
      )}

      {/* Grouped assets */}
      <div style={{ padding: '0 16px' }}>
        {ALL_CATS.map(cat => {
          const items = grouped[cat]
          if (items.length === 0) return null
          const total = items.reduce((s, a) => s + a.valueVND, 0)
          return (
            <div key={cat} style={{ marginBottom: 16 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 8, alignItems: 'center' }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                  <span style={{ fontSize: 16 }}>{CAT_INFO[cat].icon}</span>
                  <span style={{ fontSize: 13, fontWeight: 600, color: '#3c3c3e' }}>{CAT_INFO[cat].label}</span>
                  <span style={{ fontSize: 12, color: '#8e8e93' }}>({items.length})</span>
                </div>
                <span style={{ fontSize: 13, fontWeight: 700, color: CAT_INFO[cat].color }}>
                  {fmtVND(total)}
                </span>
              </div>
              <div style={{ background: 'white', borderRadius: 16, overflow: 'hidden' }}>
                {items.map((a, i) => {
                  const gain = a.valueVND - a.costVND
                  const gainPct = a.costVND > 0 ? (gain / a.costVND) * 100 : 0
                  return (
                    <div key={a.id}>
                      {i > 0 && <div style={{ height: 1, background: '#f2f2f7', marginLeft: 60 }} />}
                      <div style={{ display: 'flex', gap: 12, padding: '13px 14px', cursor: 'pointer', alignItems: 'center' }}
                        onClick={() => onEdit(a)}>
                        <div style={{
                          width: 42, height: 42, borderRadius: 12,
                          background: CAT_INFO[cat].lightBg,
                          display: 'flex', alignItems: 'center', justifyContent: 'center',
                          fontSize: 22, flexShrink: 0,
                        }}>{CAT_INFO[cat].icon}</div>
                        <div style={{ flex: 1, minWidth: 0 }}>
                          <div style={{ fontSize: 14, fontWeight: 600, color: '#1c1c1e', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>{a.name}</div>
                          <div style={{ fontSize: 12, color: '#8e8e93', marginTop: 2 }}>Vốn: {fmtVND(a.costVND)}</div>
                        </div>
                        <div style={{ textAlign: 'right', flexShrink: 0 }}>
                          <div style={{ fontSize: 14, fontWeight: 700, color: '#1c1c1e' }}>{fmtVND(a.valueVND)}</div>
                          <div style={{ fontSize: 12, fontWeight: 600, color: gain >= 0 ? '#1B8C3E' : '#CC2A1A', marginTop: 2 }}>
                            {gain >= 0 ? '+' : ''}{gainPct.toFixed(1)}%
                          </div>
                        </div>
                        <div style={{ color: '#c7c7cc', fontSize: 14, flexShrink: 0 }}>›</div>
                      </div>
                    </div>
                  )
                })}
              </div>
            </div>
          )
        })}
      </div>
    </div>
  )
}

// ─────────────────────────────────────────────────────────────
// ADD/EDIT FORM
// ─────────────────────────────────────────────────────────────
const BLANK: FormData = {
  category: 'gold',
  name: '',
  notes: '',
  goldQty: undefined,
  goldUnit: 'chi',
  goldBuyPrice: undefined,
  goldCurrentPrice: undefined,
  cashCurrency: 'VND',
  cashAmount: undefined,
  cashRate: 25000,
  savingsBank: '',
  savingsAmount: undefined,
  savingsRate: undefined,
  savingsStart: new Date().toISOString().split('T')[0],
  savingsMaturity: '',
  stockTicker: '',
  stockShares: undefined,
  stockAvgPrice: undefined,
  stockCurrentPrice: undefined,
  fundCode: '',
  fundUnits: undefined,
  fundBuyNAV: undefined,
  fundCurrentNAV: undefined,
  cryptoSymbol: '',
  cryptoQty: undefined,
  cryptoBuyPrice: undefined,
  cryptoCurrentPrice: undefined,
  cryptoCurrency: 'USD',
  cryptoUsdRate: 25000,
}

const Field: React.FC<{
  label: string
  children: React.ReactNode
}> = ({ label, children }) => (
  <div style={{ marginBottom: 14 }}>
    <div style={{ fontSize: 12, color: '#636366', fontWeight: 500, marginBottom: 6, textTransform: 'uppercase', letterSpacing: 0.4 }}>{label}</div>
    {children}
  </div>
)

const Input: React.FC<{
  value: string | number | undefined
  onChange: (v: string) => void
  type?: string
  placeholder?: string
  style?: React.CSSProperties
}> = ({ value, onChange, type = 'text', placeholder, style }) => (
  <input
    type={type}
    inputMode={type === 'number' ? 'decimal' : undefined}
    value={value ?? ''}
    onChange={e => onChange(e.target.value)}
    placeholder={placeholder}
    style={{
      width: '100%', boxSizing: 'border-box',
      padding: '10px 12px', borderRadius: 10,
      border: '1.5px solid #e5e5ea', fontSize: 15,
      background: 'white', color: '#1c1c1e',
      outline: 'none', appearance: 'none',
      ...style,
    }}
  />
)

const Select: React.FC<{
  value: string | undefined
  onChange: (v: string) => void
  options: { value: string; label: string }[]
}> = ({ value, onChange, options }) => (
  <select
    value={value ?? ''}
    onChange={e => onChange(e.target.value)}
    style={{
      width: '100%', boxSizing: 'border-box',
      padding: '10px 12px', borderRadius: 10,
      border: '1.5px solid #e5e5ea', fontSize: 15,
      background: 'white', color: '#1c1c1e',
      outline: 'none', appearance: 'none',
    }}
  >
    {options.map(o => <option key={o.value} value={o.value}>{o.label}</option>)}
  </select>
)

const AddEditForm: React.FC<{
  asset: Asset | null
  onSave: (a: Asset) => void
  onCancel: () => void
  onDelete?: () => void
}> = ({ asset, onSave, onCancel, onDelete }) => {
  const [step, setStep] = useState<'category' | 'form'>(asset ? 'form' : 'category')
  const [form, setForm] = useState<FormData>(() => {
    if (!asset) return { ...BLANK }
    const { id, createdAt, costVND, valueVND, ...rest } = asset
    return rest
  })

  const set = useCallback(<K extends keyof FormData>(k: K, v: FormData[K]) => {
    setForm(prev => ({ ...prev, [k]: v }))
  }, [])

  const { costVND, valueVND } = useMemo(() => computeValues(form), [form])
  const gain = valueVND - costVND
  const gainPct = costVND > 0 ? (gain / costVND) * 100 : 0

  const handleSave = () => {
    if (!form.name.trim()) { alert('Vui lòng nhập tên tài sản'); return }
    const saved: Asset = {
      id: asset?.id ?? uid(),
      createdAt: asset?.createdAt ?? new Date().toISOString(),
      costVND,
      valueVND,
      ...form,
      name: form.name.trim(),
    }
    onSave(saved)
  }

  const ci = CAT_INFO[form.category]

  // ── Step 1: Choose category ──
  if (step === 'category') {
    return (
      <div style={{ padding: '0 16px', paddingBottom: 40 }}>
        <div style={{ fontSize: 18, fontWeight: 700, marginBottom: 6, color: '#1c1c1e' }}>Chọn loại tài sản</div>
        <div style={{ fontSize: 14, color: '#636366', marginBottom: 20 }}>Bạn muốn thêm loại tài sản nào?</div>
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
          {ALL_CATS.map(c => {
            const info = CAT_INFO[c]
            const selected = form.category === c
            return (
              <button key={c} onClick={() => { set('category', c); setStep('form') }}
                style={{
                  border: selected ? `2px solid ${info.color}` : '2px solid #e5e5ea',
                  background: selected ? info.lightBg : 'white',
                  borderRadius: 16, padding: '18px 14px',
                  cursor: 'pointer', textAlign: 'left',
                  transition: 'all 0.15s',
                }}
              >
                <div style={{ fontSize: 30, marginBottom: 10 }}>{info.icon}</div>
                <div style={{ fontSize: 14, fontWeight: 600, color: '#1c1c1e' }}>{info.label}</div>
              </button>
            )
          })}
        </div>
      </div>
    )
  }

  // ── Step 2: Form ──
  return (
    <div style={{ paddingBottom: 130 }}>
      {/* Category badge */}
      <div style={{ padding: '0 16px 14px' }}>
        <button onClick={() => !asset && setStep('category')}
          style={{
            display: 'inline-flex', alignItems: 'center', gap: 6,
            padding: '6px 12px', borderRadius: 20,
            background: ci.lightBg, border: `1.5px solid ${ci.color}20`,
            cursor: asset ? 'default' : 'pointer',
          }}
        >
          <span style={{ fontSize: 16 }}>{ci.icon}</span>
          <span style={{ fontSize: 13, fontWeight: 600, color: ci.color }}>{ci.label}</span>
          {!asset && <span style={{ fontSize: 12, color: '#8e8e93' }}>› Đổi</span>}
        </button>
      </div>

      <div style={{ padding: '0 16px' }}>
        {/* Name */}
        <Field label="Tên tài sản">
          <Input value={form.name} onChange={v => set('name', v)} placeholder={`VD: ${ci.label} SJC, Tiết kiệm VCB...`} />
        </Field>

        {/* Gold fields */}
        {form.category === 'gold' && <>
          <div style={{ display: 'flex', gap: 10 }}>
            <div style={{ flex: 2 }}>
              <Field label="Số lượng">
                <Input type="number" value={form.goldQty} onChange={v => set('goldQty', Number(v))} placeholder="0" />
              </Field>
            </div>
            <div style={{ flex: 1 }}>
              <Field label="Đơn vị">
                <Select value={form.goldUnit} onChange={v => set('goldUnit', v)}
                  options={[{ value: 'chi', label: 'Chỉ' }, { value: 'luong', label: 'Lượng' }, { value: 'gram', label: 'Gram' }, { value: 'oz', label: 'Oz' }]}
                />
              </Field>
            </div>
          </div>
          <div style={{ display: 'flex', gap: 10 }}>
            <div style={{ flex: 1 }}>
              <Field label="Giá mua (₫/đvt)">
                <Input type="number" value={form.goldBuyPrice} onChange={v => set('goldBuyPrice', Number(v))} placeholder="8.500.000" />
              </Field>
            </div>
            <div style={{ flex: 1 }}>
              <Field label="Giá hiện tại (₫/đvt)">
                <Input type="number" value={form.goldCurrentPrice} onChange={v => set('goldCurrentPrice', Number(v))} placeholder="8.600.000" />
              </Field>
            </div>
          </div>
        </>}

        {/* Cash fields */}
        {form.category === 'cash' && <>
          <Field label="Loại tiền">
            <Select value={form.cashCurrency} onChange={v => set('cashCurrency', v)}
              options={[
                { value: 'VND', label: '🇻🇳 VND - Đồng Việt Nam' },
                { value: 'USD', label: '🇺🇸 USD - Đô la Mỹ' },
                { value: 'EUR', label: '🇪🇺 EUR - Euro' },
                { value: 'JPY', label: '🇯🇵 JPY - Yên Nhật' },
                { value: 'SGD', label: '🇸🇬 SGD - Đô la Singapore' },
                { value: 'GBP', label: '🇬🇧 GBP - Bảng Anh' },
              ]}
            />
          </Field>
          <Field label="Số tiền">
            <Input type="number" value={form.cashAmount} onChange={v => set('cashAmount', Number(v))} placeholder="0" />
          </Field>
          {form.cashCurrency !== 'VND' && (
            <Field label={`Tỷ giá (₫/${form.cashCurrency})`}>
              <Input type="number" value={form.cashRate} onChange={v => set('cashRate', Number(v))} placeholder="25000" />
            </Field>
          )}
        </>}

        {/* Savings fields */}
        {form.category === 'savings' && <>
          <Field label="Ngân hàng">
            <Input value={form.savingsBank} onChange={v => set('savingsBank', v)} placeholder="Vietcombank, BIDV, Techcombank..." />
          </Field>
          <Field label="Số tiền gửi (₫)">
            <Input type="number" value={form.savingsAmount} onChange={v => set('savingsAmount', Number(v))} placeholder="0" />
          </Field>
          <div style={{ display: 'flex', gap: 10 }}>
            <div style={{ flex: 1 }}>
              <Field label="Lãi suất (%/năm)">
                <Input type="number" value={form.savingsRate} onChange={v => set('savingsRate', Number(v))} placeholder="5.5" />
              </Field>
            </div>
          </div>
          <div style={{ display: 'flex', gap: 10 }}>
            <div style={{ flex: 1 }}>
              <Field label="Ngày gửi">
                <Input type="date" value={form.savingsStart} onChange={v => set('savingsStart', v)} />
              </Field>
            </div>
            <div style={{ flex: 1 }}>
              <Field label="Ngày đáo hạn">
                <Input type="date" value={form.savingsMaturity} onChange={v => set('savingsMaturity', v)} />
              </Field>
            </div>
          </div>
        </>}

        {/* Stocks fields */}
        {form.category === 'stocks' && <>
          <Field label="Mã chứng khoán">
            <Input value={form.stockTicker} onChange={v => set('stockTicker', v.toUpperCase())} placeholder="VNM, VIC, VHM, HPG..." />
          </Field>
          <Field label="Số lượng cổ phiếu">
            <Input type="number" value={form.stockShares} onChange={v => set('stockShares', Number(v))} placeholder="100" />
          </Field>
          <div style={{ display: 'flex', gap: 10 }}>
            <div style={{ flex: 1 }}>
              <Field label="Giá mua TB (₫/CP)">
                <Input type="number" value={form.stockAvgPrice} onChange={v => set('stockAvgPrice', Number(v))} placeholder="50000" />
              </Field>
            </div>
            <div style={{ flex: 1 }}>
              <Field label="Giá hiện tại (₫/CP)">
                <Input type="number" value={form.stockCurrentPrice} onChange={v => set('stockCurrentPrice', Number(v))} placeholder="55000" />
              </Field>
            </div>
          </div>
        </>}

        {/* Funds fields */}
        {form.category === 'funds' && <>
          <Field label="Mã quỹ">
            <Input value={form.fundCode} onChange={v => set('fundCode', v.toUpperCase())} placeholder="SSIAM, VESAF, VFMVN30..." />
          </Field>
          <Field label="Số đơn vị quỹ">
            <Input type="number" value={form.fundUnits} onChange={v => set('fundUnits', Number(v))} placeholder="1000" />
          </Field>
          <div style={{ display: 'flex', gap: 10 }}>
            <div style={{ flex: 1 }}>
              <Field label="NAV mua (₫/đvq)">
                <Input type="number" value={form.fundBuyNAV} onChange={v => set('fundBuyNAV', Number(v))} placeholder="20000" />
              </Field>
            </div>
            <div style={{ flex: 1 }}>
              <Field label="NAV hiện tại (₫/đvq)">
                <Input type="number" value={form.fundCurrentNAV} onChange={v => set('fundCurrentNAV', Number(v))} placeholder="22000" />
              </Field>
            </div>
          </div>
        </>}

        {/* Crypto fields */}
        {form.category === 'crypto' && <>
          <Field label="Ký hiệu">
            <Input value={form.cryptoSymbol} onChange={v => set('cryptoSymbol', v.toUpperCase())} placeholder="BTC, ETH, BNB, SOL..." />
          </Field>
          <Field label="Số lượng">
            <Input type="number" value={form.cryptoQty} onChange={v => set('cryptoQty', Number(v))} placeholder="0.5" />
          </Field>
          <Field label="Đơn vị tiền giá">
            <Select value={form.cryptoCurrency} onChange={v => set('cryptoCurrency', v)}
              options={[{ value: 'USD', label: 'USD (Đô la Mỹ)' }, { value: 'VND', label: 'VND (Đồng)' }]}
            />
          </Field>
          {form.cryptoCurrency === 'USD' && (
            <Field label="Tỷ giá USD/VND">
              <Input type="number" value={form.cryptoUsdRate} onChange={v => set('cryptoUsdRate', Number(v))} placeholder="25000" />
            </Field>
          )}
          <div style={{ display: 'flex', gap: 10 }}>
            <div style={{ flex: 1 }}>
              <Field label={`Giá mua TB (${form.cryptoCurrency})`}>
                <Input type="number" value={form.cryptoBuyPrice} onChange={v => set('cryptoBuyPrice', Number(v))} placeholder="60000" />
              </Field>
            </div>
            <div style={{ flex: 1 }}>
              <Field label={`Giá hiện tại (${form.cryptoCurrency})`}>
                <Input type="number" value={form.cryptoCurrentPrice} onChange={v => set('cryptoCurrentPrice', Number(v))} placeholder="65000" />
              </Field>
            </div>
          </div>
        </>}

        {/* Notes */}
        <Field label="Ghi chú">
          <textarea
            value={form.notes}
            onChange={e => set('notes', e.target.value)}
            placeholder="Ghi chú thêm (không bắt buộc)..."
            rows={2}
            style={{
              width: '100%', boxSizing: 'border-box',
              padding: '10px 12px', borderRadius: 10,
              border: '1.5px solid #e5e5ea', fontSize: 15,
              background: 'white', color: '#1c1c1e',
              outline: 'none', fontFamily: 'inherit',
            }}
          />
        </Field>

        {/* Computed preview */}
        {(costVND > 0 || valueVND > 0) && (
          <div style={{
            background: gain >= 0 ? '#EDFFF3' : '#FFE9E8',
            borderRadius: 14, padding: '14px 16px',
            marginBottom: 16,
            border: `1px solid ${gain >= 0 ? '#30D15830' : '#FF453A30'}`,
          }}>
            <div style={{ fontSize: 12, color: '#636366', marginBottom: 10, fontWeight: 600, textTransform: 'uppercase' }}>Tóm tắt</div>
            <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 6 }}>
              <span style={{ fontSize: 13, color: '#636366' }}>Vốn đầu tư</span>
              <span style={{ fontSize: 13, fontWeight: 600 }}>{fmtFull(costVND)}</span>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 6 }}>
              <span style={{ fontSize: 13, color: '#636366' }}>Giá trị hiện tại</span>
              <span style={{ fontSize: 13, fontWeight: 700 }}>{fmtFull(valueVND)}</span>
            </div>
            <div style={{ height: 1, background: '#e5e5ea', margin: '8px 0' }} />
            <div style={{ display: 'flex', justifyContent: 'space-between' }}>
              <span style={{ fontSize: 13, fontWeight: 600, color: gain >= 0 ? '#1B8C3E' : '#CC2A1A' }}>
                {gain >= 0 ? 'Lãi' : 'Lỗ'}
              </span>
              <span style={{ fontSize: 14, fontWeight: 700, color: gain >= 0 ? '#1B8C3E' : '#CC2A1A' }}>
                {gain >= 0 ? '+' : ''}{fmtFull(gain)} ({gainPct >= 0 ? '+' : ''}{gainPct.toFixed(1)}%)
              </span>
            </div>
          </div>
        )}

        {/* Buttons */}
        <button onClick={handleSave} style={{
          width: '100%', padding: '15px', borderRadius: 14,
          border: 'none', background: '#007AFF', color: 'white',
          fontSize: 16, fontWeight: 600, cursor: 'pointer', marginBottom: 12,
        }}>
          {asset ? 'Cập nhật tài sản' : 'Thêm tài sản'}
        </button>

        {onDelete && (
          <button onClick={() => { if (confirm('Xóa tài sản này?')) onDelete() }}
            style={{
              width: '100%', padding: '15px', borderRadius: 14,
              border: 'none', background: '#FFE9E8', color: '#CC2A1A',
              fontSize: 16, fontWeight: 600, cursor: 'pointer', marginBottom: 12,
            }}>
            Xóa tài sản
          </button>
        )}
      </div>
    </div>
  )
}

// ─────────────────────────────────────────────────────────────
// SETTINGS SCREEN
// ─────────────────────────────────────────────────────────────
const Settings: React.FC<{
  assets: Asset[]
  onClearAll: () => void
}> = ({ assets, onClearAll }) => {
  const totalValue = assets.reduce((s, a) => s + a.valueVND, 0)
  const totalCost = assets.reduce((s, a) => s + a.costVND, 0)

  const handleExport = () => {
    const data = JSON.stringify(assets, null, 2)
    const blob = new Blob([data], { type: 'application/json' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `tai-san-${new Date().toISOString().split('T')[0]}.json`
    a.click()
    URL.revokeObjectURL(url)
  }

  const handleImport = () => {
    const input = document.createElement('input')
    input.type = 'file'
    input.accept = '.json'
    input.onchange = (e) => {
      const file = (e.target as HTMLInputElement).files?.[0]
      if (!file) return
      const reader = new FileReader()
      reader.onload = (ev) => {
        try {
          const imported = JSON.parse(ev.target?.result as string)
          if (Array.isArray(imported)) {
            persist(imported)
            window.location.reload()
          }
        } catch { alert('File không hợp lệ') }
      }
      reader.readAsText(file)
    }
    input.click()
  }

  const StatRow = ({ label, value }: { label: string; value: string }) => (
    <div style={{ display: 'flex', justifyContent: 'space-between', padding: '12px 0', borderBottom: '1px solid #f2f2f7' }}>
      <span style={{ fontSize: 14, color: '#636366' }}>{label}</span>
      <span style={{ fontSize: 14, fontWeight: 600, color: '#1c1c1e' }}>{value}</span>
    </div>
  )

  const ActionBtn = ({ label, icon, color, onClick }: { label: string; icon: string; color: string; onClick: () => void }) => (
    <button onClick={onClick} style={{
      width: '100%', display: 'flex', alignItems: 'center', gap: 14,
      padding: '14px 16px', background: 'white', border: 'none',
      cursor: 'pointer', marginBottom: 1,
    }}>
      <div style={{
        width: 36, height: 36, borderRadius: 9, background: color,
        display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 18, flexShrink: 0,
      }}>{icon}</div>
      <span style={{ fontSize: 15, color: '#1c1c1e' }}>{label}</span>
      <span style={{ marginLeft: 'auto', color: '#c7c7cc', fontSize: 14 }}>›</span>
    </button>
  )

  return (
    <div style={{ padding: '0 16px', paddingBottom: 110 }}>
      <div style={{ background: 'white', borderRadius: 16, padding: '16px', marginBottom: 16 }}>
        <div style={{ fontSize: 14, fontWeight: 600, color: '#636366', marginBottom: 8 }}>THỐNG KÊ</div>
        <StatRow label="Số tài sản" value={`${assets.length} khoản`} />
        <StatRow label="Tổng giá trị" value={fmtVND(totalValue)} />
        <StatRow label="Tổng vốn" value={fmtVND(totalCost)} />
        <StatRow label="Lãi/lỗ" value={`${totalValue - totalCost >= 0 ? '+' : ''}${fmtVND(totalValue - totalCost)}`} />
      </div>

      <div style={{ background: 'white', borderRadius: 16, overflow: 'hidden', marginBottom: 16 }}>
        <ActionBtn label="Xuất dữ liệu (JSON)" icon="📤" color="#E5F2FF" onClick={handleExport} />
        <ActionBtn label="Nhập dữ liệu (JSON)" icon="📥" color="#EDFFF3" onClick={handleImport} />
      </div>

      <div style={{ background: 'white', borderRadius: 16, overflow: 'hidden' }}>
        <button onClick={() => { if (confirm('Xóa tất cả dữ liệu? Không thể hoàn tác.')) onClearAll() }}
          style={{
            width: '100%', display: 'flex', alignItems: 'center', gap: 14,
            padding: '14px 16px', background: 'none', border: 'none', cursor: 'pointer',
          }}>
          <div style={{
            width: 36, height: 36, borderRadius: 9, background: '#FFE9E8',
            display: 'flex', alignItems: 'center', justifyContent: 'center', fontSize: 18,
          }}>🗑️</div>
          <span style={{ fontSize: 15, color: '#CC2A1A' }}>Xóa tất cả dữ liệu</span>
        </button>
      </div>

      <div style={{ textAlign: 'center', marginTop: 32, color: '#8e8e93', fontSize: 13 }}>
        <div style={{ fontSize: 24, marginBottom: 8 }}>💼</div>
        <div style={{ fontWeight: 600 }}>Quản lý Tài sản</div>
        <div style={{ marginTop: 4 }}>Dữ liệu lưu trên thiết bị của bạn</div>
      </div>
    </div>
  )
}

// ─────────────────────────────────────────────────────────────
// MAIN PAGE
// ─────────────────────────────────────────────────────────────
const AssetManagerPage: NextPage = () => {
  const [assets, setAssets] = useState<Asset[]>([])
  const [screen, setScreen] = useState<Screen>('overview')
  const [editing, setEditing] = useState<Asset | null>(null)
  const [mounted, setMounted] = useState(false)

  useEffect(() => {
    setAssets(loadData())
    setMounted(true)
  }, [])

  const saveAsset = useCallback((a: Asset) => {
    setAssets(prev => {
      const next = prev.find(x => x.id === a.id)
        ? prev.map(x => x.id === a.id ? a : x)
        : [...prev, a]
      persist(next)
      return next
    })
    setEditing(null)
    setScreen('assets')
  }, [])

  const deleteAsset = useCallback((id: string) => {
    setAssets(prev => {
      const next = prev.filter(x => x.id !== id)
      persist(next)
      return next
    })
  }, [])

  const handleEdit = (a: Asset) => { setEditing(a); setScreen('edit') }
  const handleAdd = () => { setEditing(null); setScreen('add') }
  const handleBack = () => setScreen(editing ? 'assets' : 'overview')

  const isFormScreen = screen === 'add' || screen === 'edit'

  const TAB_NAV = [
    { id: 'overview' as Screen, icon: '🏠', label: 'Tổng quan' },
    { id: 'assets' as Screen, icon: '📋', label: 'Tài sản' },
    { id: 'settings' as Screen, icon: '⚙️', label: 'Cài đặt' },
  ]

  const screenTitle: Record<Screen, string> = {
    overview: 'Tài sản',
    assets: 'Danh sách',
    settings: 'Cài đặt',
    add: 'Thêm tài sản',
    edit: 'Chỉnh sửa',
  }

  if (!mounted) return null

  return (
    <>
      <Head>
        <title>Quản lý Tài sản</title>
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
        <meta name="theme-color" content="#f2f2f7" />
      </Head>

      <style>{`
        * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
        body { background: #e5e5ea; }
        input[type=number]::-webkit-inner-spin-button,
        input[type=number]::-webkit-outer-spin-button { -webkit-appearance: none; }
        ::-webkit-scrollbar { display: none; }
        button:active { opacity: 0.7; }
      `}</style>

      <div style={{
        maxWidth: 430, margin: '0 auto', minHeight: '100vh',
        background: '#f2f2f7',
        fontFamily: '-apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", sans-serif',
        position: 'relative',
      }}>
        {/* iOS status bar space */}
        <div style={{ height: 'env(safe-area-inset-top, 44px)', background: '#f2f2f7' }} />

        {/* Header */}
        <div style={{
          padding: '8px 20px 12px',
          display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end',
          background: '#f2f2f7',
          position: 'sticky', top: 'env(safe-area-inset-top, 0)', zIndex: 10,
        }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            {isFormScreen && (
              <button onClick={handleBack} style={{
                border: 'none', background: 'none', cursor: 'pointer',
                color: '#007AFF', fontSize: 16, padding: '0 4px',
                display: 'flex', alignItems: 'center',
              }}>‹ Quay lại</button>
            )}
            <div>
              <div style={{ fontSize: 26, fontWeight: 700, color: '#1c1c1e', lineHeight: 1.2 }}>
                {screenTitle[screen]}
              </div>
              {screen === 'overview' && (
                <div style={{ fontSize: 12, color: '#8e8e93', marginTop: 2 }}>
                  {new Date().toLocaleDateString('vi-VN', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })}
                </div>
              )}
            </div>
          </div>
          {!isFormScreen && screen !== 'settings' && (
            <button onClick={handleAdd} style={{
              width: 34, height: 34, borderRadius: 17,
              background: '#007AFF', color: 'white',
              border: 'none', fontSize: 22, cursor: 'pointer',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
              paddingBottom: 2,
            }}>+</button>
          )}
        </div>

        {/* Screen content */}
        <div style={{ overflowY: 'auto' }}>
          {screen === 'overview' && <Overview assets={assets} />}
          {screen === 'assets' && (
            <AssetList assets={assets} onEdit={handleEdit} onDelete={deleteAsset} />
          )}
          {(screen === 'add' || screen === 'edit') && (
            <AddEditForm
              asset={editing}
              onSave={saveAsset}
              onCancel={handleBack}
              onDelete={editing ? () => { deleteAsset(editing.id); setEditing(null); setScreen('assets') } : undefined}
            />
          )}
          {screen === 'settings' && (
            <Settings assets={assets} onClearAll={() => { setAssets([]); persist([]) }} />
          )}
        </div>

        {/* Bottom tab bar */}
        {!isFormScreen && (
          <div style={{
            position: 'fixed', bottom: 0,
            left: '50%', transform: 'translateX(-50%)',
            width: '100%', maxWidth: 430,
            background: 'rgba(249,249,249,0.92)',
            backdropFilter: 'blur(20px)',
            WebkitBackdropFilter: 'blur(20px)',
            borderTop: '1px solid rgba(0,0,0,0.1)',
            display: 'flex', alignItems: 'center',
            paddingBottom: 'env(safe-area-inset-bottom, 8px)',
            zIndex: 100,
          }}>
            {TAB_NAV.map((tab, i) => {
              const active = screen === tab.id
              return (
                <React.Fragment key={tab.id}>
                  {i === 1 && (
                    <button onClick={handleAdd} style={{
                      width: 56, height: 56, borderRadius: 28,
                      background: 'linear-gradient(135deg, #007AFF, #0051CC)',
                      color: 'white', border: 'none', fontSize: 26,
                      cursor: 'pointer',
                      display: 'flex', alignItems: 'center', justifyContent: 'center',
                      boxShadow: '0 4px 16px rgba(0,122,255,0.45)',
                      marginBottom: 4, flexShrink: 0,
                    }}>+</button>
                  )}
                  <button onClick={() => setScreen(tab.id)}
                    style={{
                      flex: 1, border: 'none', background: 'transparent',
                      padding: '10px 0 4px', cursor: 'pointer',
                      display: 'flex', flexDirection: 'column',
                      alignItems: 'center', gap: 3,
                    }}>
                    <span style={{ fontSize: 22 }}>{tab.icon}</span>
                    <span style={{ fontSize: 10, color: active ? '#007AFF' : '#8e8e93', fontWeight: active ? 600 : 400 }}>
                      {tab.label}
                    </span>
                  </button>
                </React.Fragment>
              )
            })}
          </div>
        )}
      </div>
    </>
  )
}

export default AssetManagerPage
