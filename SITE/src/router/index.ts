import { createRouter, createWebHashHistory } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import LoginView from '@/views/LoginView.vue'
import DashboardView from '@/views/DashboardView.vue'
import FiliaisView from '@/views/FiliaisView.vue'
import FuncionariosView from '@/views/FuncionariosView.vue'
import ChatView from '@/views/ChatView.vue'
import ClientsView from '@/views/ClientsView.vue'
import ReportsView from '@/views/ReportsView.vue'
import FinancialView from '@/views/FinancialView.vue'

const router = createRouter({
  history: createWebHashHistory('/'),
  routes: [
    {
      path: '/',
      redirect: '/dashboard'
    },
    {
      path: '/login',
      name: 'login',
      component: LoginView
    },
    {
      path: '/dashboard',
      name: 'dashboard',
      component: DashboardView,
      meta: { requiresAuth: true }
    },
    {
      path: '/admin/dashboard',
      redirect: '/dashboard'
    },
    {
      path: '/admin/filiais',
      name: 'admin-filiais',
      component: FiliaisView,
      meta: { requiresAuth: true, requiresAdmin: true }
    },
    {
      path: '/admin/funcionarios',
      name: 'admin-funcionarios',
      component: FuncionariosView,
      meta: { requiresAuth: true, requiresAdmin: true }
    },
    {
      path: '/chat',
      name: 'chat',
      component: ChatView,
      meta: { requiresAuth: true }
    },
    {
      path: '/clients',
      name: 'clients',
      component: ClientsView,
      meta: { requiresAuth: true }
    },
    {
      path: '/reports',
      name: 'reports',
      component: ReportsView,
      meta: { requiresAuth: true }
    },
    {
      path: '/financial',
      name: 'financial',
      component: FinancialView,
      meta: { requiresAuth: true }
    }
  ]
})

router.beforeEach((to, _from, next) => {
  const authStore = useAuthStore()

  if (to.name === 'login') {
    return authStore.isAuthenticated ? next('/dashboard') : next()
  }

  if (to.meta.requiresAuth && !authStore.isAuthenticated) {
    return next('/login')
  }

  if (to.meta.requiresAdmin) {
    const user = authStore.user
    const isMatrizAdmin =
      user?.organizacao_id === 'matriz-master' && ['admin', 'super_admin'].includes(user?.role ?? '')
    if (!isMatrizAdmin) {
      return next('/dashboard')
    }
  }

  next()
})

export default router