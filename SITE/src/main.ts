import { createApp } from 'vue'
import { createPinia } from 'pinia'
import App from './App.vue'
import router from './router'
import { useAuthStore } from './stores/auth'
import './assets/css/main.css'

const app = createApp(App)

app.use(createPinia())
useAuthStore().initializeAuth()
app.use(router)

app.mount('#app')