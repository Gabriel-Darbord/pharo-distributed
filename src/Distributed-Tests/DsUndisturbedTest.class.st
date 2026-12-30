"
I check that a DsUndisturbed evaluates its block to the end when the process that waits for it is stopped.
"
Class {
	#name : 'DsUndisturbedTest',
	#superclass : 'TestCase',
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'tests' }
DsUndisturbedTest >> testAnswersTheValueOrSignalsTheError [

	self assert: (DsUndisturbed value: [ 3 + 4 ]) equals: 7.
	self should: [ DsUndisturbed value: [ KeyNotFound signal ] ] raise: KeyNotFound.
	self assert: (DsUndisturbed evaluate: [ 3 + 4 ] thenAlways: [ 0 ]) equals: 7.
	self should: [ DsUndisturbed evaluate: [ 0 ] thenAlways: [ KeyNotFound signal ] ] raise: KeyNotFound
]

{ #category : 'tests' }
DsUndisturbedTest >> testEndsItsBlockWhenTheProcessIsStopped [

	| leave ended |
	leave := Semaphore new.
	ended := Semaphore new.
	self
		should: [
				[
					DsUndisturbed value: [
							leave wait.
							ended signal ] ] valueWithin: 5 milliSeconds onTimeout: [ KeyNotFound signal ] ]
		raise: KeyNotFound.
	leave signal.
	self deny: (ended waitTimeoutSeconds: 5)
]

{ #category : 'tests' }
DsUndisturbedTest >> testEvaluatesABlockInABlockAtOnce [

	| outer inner |
	DsUndisturbed value: [
			outer := Processor activeProcess.
			DsUndisturbed value: [ inner := Processor activeProcess ] ].
	self assert: inner identicalTo: outer.
	self deny: inner identicalTo: Processor activeProcess.
	self assert: DsUndisturbed current isNil
]

{ #category : 'tests' }
DsUndisturbedTest >> testEvaluatesTheEndOfABlockThatFails [

	| hasEnded |
	hasEnded := false.
	self should: [ DsUndisturbed evaluate: [ KeyNotFound signal ] thenAlways: [ hasEnded := true ] ] raise: KeyNotFound.
	self assert: hasEnded
]

{ #category : 'tests' }
DsUndisturbedTest >> testEvaluatesTheEndOnceWhereverATimeLimitFalls [

	| number begun ended |
	number := 0.
	begun := Set new.
	ended := Bag new.
	200 timesRepeat: [
			[
				[
					| mine |
					mine := number := number + 1.
					DsUndisturbed evaluate: [ begun add: mine ] thenAlways: [ ended add: mine ] ] repeat ]
				valueWithin: 1 milliSecond
				onTimeout: [ ] ].
	"One that nobody could tell looks each second."
	1500 milliSeconds wait.
	self assertEmpty: (begun reject: [ :each | ended includes: each ]).
	self assertEmpty: (ended asSet select: [ :each | (ended occurrencesOf: each) > 1 ])
]

{ #category : 'tests' }
DsUndisturbedTest >> testWaitEndsWhenTheProcessOfTheBlockIsEnded [
	"SUnit does that after a test."

	| ended |
	ended := Semaphore new.
	[
		[ DsUndisturbed value: [ Processor activeProcess terminate ] ]
			on: DsError
			do: [ :error | ended signal ] ] fork.
	self deny: (ended waitTimeoutSeconds: 5)
]
