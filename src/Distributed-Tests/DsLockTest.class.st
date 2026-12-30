"
I check that a DsLock lets one process in at a time, whatever happens to the others.

Five of my tests come from H2LockTest of pharo-http2, https://github.com/Gabriel-Darbord/pharo-http2 at f89ab0721ab47fe0e0a431f6a7b4a81b9d3b0bb1, under the same MIT licence: testIsFreeWhenTheOnlyOneItWokeIsStopped, testLetsNobodyInBeforeTheOneItWoke, testStaysInOrderWhenAWaitingProcessIsStopped, testStaysInOrderWhenItsBlockFails and testWakesTheNextWhenTheOneItWokeIsStopped.
"
Class {
	#name : 'DsLockTest',
	#superclass : 'TestCase',
	#instVars : [
		'lock'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'helpers' }
DsLockTest >> assertIsInOrder [

	| inside most done |
	inside := most := 0.
	done := Semaphore new.
	10 timesRepeat: [
			[
				lock critical: [
						inside := inside + 1.
						most := most max: inside.
						1 milliSecond wait.
						inside := inside - 1 ].
				done signal ] forkAt: Processor activePriority + 1 ].
	10 timesRepeat: [ self deny: (done waitTimeoutSeconds: 5) ].
	self assert: most equals: 1
]

{ #category : 'running' }
DsLockTest >> setUp [

	super setUp.
	lock := DsLock new
]

{ #category : 'tests' }
DsLockTest >> testAnswersTheValueOfItsBlock [

	self assert: (lock critical: [ 3 + 4 ]) equals: 7
]

{ #category : 'tests' }
DsLockTest >> testEndsTheBlockOfAProcessThatIsStopped [
	"By a time limit or for good. The process leaves at once, and the lock is free when the block has ended."

	| leave ended process |
	leave := Semaphore new.
	ended := 0.
	[
		lock critical: [
				leave wait.
				ended := ended + 1 ] ] valueWithin: 5 milliSeconds onTimeout: [ ].
	self assert: ended equals: 0.
	leave signal.
	process := [
		           lock critical: [
				           leave wait.
				           ended := ended + 1 ] ] forkAt: Processor activePriority + 1.
	process terminate.
	self assert: process isTerminated.
	self assert: ended equals: 1.
	leave signal.
	self assertIsInOrder.
	self assert: ended equals: 2
]

{ #category : 'tests' }
DsLockTest >> testIsFreeWhenTheOnlyOneItWokeIsStopped [
	"The first one is awake, but has not run yet, and nobody waits behind it."

	| leave first |
	leave := Semaphore new.
	[ lock critical: [ leave wait ] ] forkAt: Processor activePriority + 1.
	first := [ lock critical: [ ] ] forkAt: Processor activePriority - 1.
	5 milliSeconds wait.
	leave signal.
	first terminate.
	self assertIsInOrder
]

{ #category : 'tests' }
DsLockTest >> testIsFreeWhereverATimeLimitFalls [
	"Into the wait, into the block, or into what #critical: does before and after them."

	200 timesRepeat: [
			| hasEntered |
			[ [ lock critical: [ ] ] repeat ] valueWithin: 1 milliSecond onTimeout: [ ].
			hasEntered := Semaphore new.
			[ lock critical: [ hasEntered signal ] ] fork.
			self deny: (hasEntered waitTimeoutSeconds: 5) ].
	self assertIsInOrder
]

{ #category : 'tests' }
DsLockTest >> testLetsItsProcessInAgain [

	self assert: (lock critical: [ lock critical: [ 3 + 4 ] ]) equals: 7.
	self assertIsInOrder
]

{ #category : 'tests' }
DsLockTest >> testLetsNobodyInBeforeTheOneItWoke [
	"The first one is awake, but has not run yet when this process asks too."

	| leave order |
	leave := Semaphore new.
	order := OrderedCollection new.
	[ lock critical: [ leave wait ] ] forkAt: Processor activePriority + 1.
	[ lock critical: [ order add: #first ] ] forkAt: Processor activePriority - 1.
	5 milliSeconds wait.
	leave signal.
	lock critical: [ order add: #second ].
	self assert: order asArray equals: #( first second )
]

{ #category : 'tests' }
DsLockTest >> testSkipsTheBlockOfAProcessThatIsStoppedBeforeItsTurn [

	| leave hasEntered |
	leave := Semaphore new.
	hasEntered := false.
	[ lock critical: [ leave wait ] ] forkAt: Processor activePriority + 1.
	[ lock critical: [ hasEntered := true ] ] valueWithin: 5 milliSeconds onTimeout: [ ].
	leave signal.
	self assertIsInOrder.
	self deny: hasEntered
]

{ #category : 'tests' }
DsLockTest >> testStaysInOrderWhenAWaitingProcessIsStopped [
	"By a time limit or for good, just when its turn comes too."

	| holder |
	20 timesRepeat: [
			| process |
			holder := [ lock critical: [ 2 milliSeconds wait ] ] forkAt: Processor activePriority + 1.
			process := [ lock critical: [ ] ] forkAt: Processor activePriority + 1.
			process terminate.
			[ lock critical: [ ] ] valueWithin: 1 milliSecond onTimeout: [ ].
			process := [ lock critical: [ ] ] forkAt: Processor activePriority - 1.
			2 milliSeconds wait.
			process terminate ].
	self assertIsInOrder
]

{ #category : 'tests' }
DsLockTest >> testStaysInOrderWhenItsBlockFails [

	self should: [ lock critical: [ KeyNotFound signal ] ] raise: KeyNotFound.
	self assertIsInOrder
]

{ #category : 'tests' }
DsLockTest >> testWakesTheNextWhenTheOneItWokeIsStopped [
	"The first one is awake, but has not run yet."

	| leave first done |
	leave := Semaphore new.
	done := Semaphore new.
	[ lock critical: [ leave wait ] ] forkAt: Processor activePriority + 1.
	first := [ lock critical: [ ] ] forkAt: Processor activePriority - 1.
	[
		lock critical: [ ].
		done signal ] forkAt: Processor activePriority - 1.
	5 milliSeconds wait.
	leave signal.
	first terminate.
	self deny: (done waitTimeoutSeconds: 5)
]
