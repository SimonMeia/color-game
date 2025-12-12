<script setup lang="ts">
import { motion } from 'motion-v'
import { ref } from 'vue'

const size = 5
const baseColor = ref('#ff0000')
const difficulty = ref(50) // 1-100, plus c'est élevé, plus c'est difficile

const mainColor = ref('#ff0000')
const differentColor = ref('#ff0000')
const differentIndex = ref(0)
const score = ref(0)
const message = ref('')
const gameKey = ref(0) // Pour forcer le re-render avec animations
const selectedIndex = ref<number | null>(null)
const isAnimating = ref(false)
const isDisappearing = ref(false)
const gameState = ref<'playing' | 'success' | 'fail'>('playing') // État du jeu

function updateGameColors() {
  console.log('New base color:', baseColor.value)
  mainColor.value = baseColor.value

  // Réinitialiser les états
  selectedIndex.value = null
  isAnimating.value = false
  isDisappearing.value = false
  gameState.value = 'playing' // Remettre en mode jeu

  // Convertir la couleur hex en RGB
  const r = parseInt(mainColor.value.slice(1, 3), 16)
  const g = parseInt(mainColor.value.slice(3, 5), 16)
  const b = parseInt(mainColor.value.slice(5, 7), 16)

  // Calculer la variation basée sur la difficulté
  // Difficulté 1 = variation de 60 (facile), difficulté 100 = variation de 10 (difficile)
  const variation = Math.max(10, Math.floor(70 - difficulty.value * 0.6))

  const newR = Math.min(255, Math.max(0, r + variation))
  const newG = Math.min(255, Math.max(0, g + variation))
  const newB = Math.min(255, Math.max(0, b + variation))

  // Convertir RGB en hex
  differentColor.value = `#${newR.toString(16).padStart(2, '0')}${newG.toString(16).padStart(2, '0')}${newB.toString(16).padStart(2, '0')}`

  // Choisir un index aléatoire pour la case différente (entre 0 et size*size-1)
  differentIndex.value = Math.floor(Math.random() * (size * size))

  // Incrémenter la clé pour forcer l'animation
  gameKey.value++
}

function getBoxColor(lineIndex: number, colIndex: number) {
  const index = (lineIndex - 1) * size + (colIndex - 1)
  return index === differentIndex.value ? differentColor.value : mainColor.value
}

function handleBoxClick(lineIndex: number, colIndex: number) {
  if (isAnimating.value) return // Empêcher les clics pendant l'animation

  const index = (lineIndex - 1) * size + (colIndex - 1)
  isAnimating.value = true
  selectedIndex.value = index

  // Étape 3: Animation de sélection avec bounce
  setTimeout(() => {
    // Étape 4: Afficher si c'est juste ou faux
    if (index === differentIndex.value) {
      // Bonne réponse !
      score.value++
      message.value = '✅ Bravo !'
      gameState.value = 'success'

      // Augmenter légèrement la difficulté
      if (difficulty.value < 100) {
        difficulty.value = Math.min(100, difficulty.value + 2)
      }
    } else {
      // Mauvaise réponse
      message.value = '❌ Raté !'
      score.value = Math.max(0, score.value - 1)
      gameState.value = 'fail'
    }
  }, 400)

  // Étape 5: Animation de disparition
  setTimeout(() => {
    isDisappearing.value = true
  }, 1200)

  // Étape 6: Changement de couleur et recommencer
  setTimeout(() => {
    message.value = ''
    updateGameColors()
  }, 1700)
}

function randomColor() {
  // Générer une couleur aléatoire
  const r = Math.floor(Math.random() * 256)
  const g = Math.floor(Math.random() * 256)
  const b = Math.floor(Math.random() * 256)

  baseColor.value = `#${r.toString(16).padStart(2, '0')}${g.toString(16).padStart(2, '0')}${b.toString(16).padStart(2, '0')}`
  updateGameColors()
}

// Initialiser les couleurs au chargement
updateGameColors()
</script>

<template>
  <main class="grid grid-cols-2 h-dvh p-4 gap-4">
    <section class="bg-red-100 h-full rounded-xl">
      <h1 class="text-center my-4 text-2xl">Settings</h1>

      <div class="px-4">
        <label class="block mb-2 font-semibold">Couleur de base</label>
        <input type="color" v-model="baseColor" class="w-full h-12 rounded cursor-pointer" />
      </div>

      <div class="px-4 mt-6">
        <label class="block mb-2 font-semibold"> Difficulté: {{ difficulty }} </label>
        <input
          type="range"
          v-model.number="difficulty"
          min="1"
          max="100"
          class="w-full"
          @input="updateGameColors"
        />
        <div class="flex justify-between text-sm text-gray-600 mt-1">
          <span>Facile</span>
          <span>Difficile</span>
        </div>
      </div>

      <div class="px-4 mt-6">
        <button
          class="w-full px-4 py-2 bg-green-500 text-white rounded-lg hover:bg-green-600"
          @click="updateGameColors"
        >
          New Game
        </button>

        <button
          class="w-full mt-3 px-4 py-2 bg-purple-500 text-white rounded-lg hover:bg-purple-600"
          @click="randomColor"
        >
          Random
        </button>
      </div>
    </section>

    <section
      class="h-full rounded-xl flex flex-col transition-colors duration-300"
      :class="{
        'bg-gray-300': gameState === 'playing',
        'bg-green-400': gameState === 'success',
        'bg-red-400': gameState === 'fail',
      }"
    >
      <h1 class="text-center my-4 text-2xl">Game</h1>

      <div class="text-center mb-4">
        <p class="text-xl font-bold">Score: {{ score }}</p>
      </div>

      <div class="flex flex-col items-center justify-center grow">
        <div v-for="line in size" :key="`line-${line}-${gameKey}`" class="flex gap-4 mb-4">
          <component
            :is="motion.div"
            v-for="col in size"
            :key="`col-${col}-${gameKey}`"
            :initial="{ scale: 0, opacity: 0 }"
            :animate="
              isDisappearing
                ? { scale: 0, opacity: 0 }
                : selectedIndex === (line - 1) * size + (col - 1)
                  ? { scale: 1.2, opacity: 1 }
                  : { scale: 1, opacity: 1 }
            "
            :transition="
              isDisappearing
                ? {
                    duration: 0.3,
                    delay: ((line - 1) * size + (col - 1)) * 0.02,
                    type: 'spring',
                    bounce: 0.3,
                  }
                : selectedIndex === (line - 1) * size + (col - 1)
                  ? {
                      type: 'spring',
                      bounce: 0.7,
                      duration: 0.4,
                    }
                  : {
                      duration: 0.3,
                      delay: ((line - 1) * size + (col - 1)) * 0.02,
                      type: 'spring',
                      bounce: 0.25,
                    }
            "
            class="game-box size-16 rounded-lg cursor-pointer"
            :class="{ 'is-animating': isAnimating }"
            :style="{
              backgroundColor: getBoxColor(line, col),
              pointerEvents: isAnimating ? 'none' : 'auto',
            }"
            @click="handleBoxClick(line, col)"
          ></component>
        </div>
      </div>
    </section>
  </main>
</template>

<style scoped></style>
