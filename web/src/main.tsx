import { StrictMode } from 'react'
import { createRoot, hydrateRoot } from 'react-dom/client'
import { App } from './App'
import './index.css'

const container = document.getElementById('root')!
const element = (
  <StrictMode>
    <App />
  </StrictMode>
)

if (container.hasChildNodes() && !container.innerHTML.includes('<!--app-html-->')) {
  hydrateRoot(container, element)
}
else {
  createRoot(container).render(element)
}
