"
I stop processes in the middle of what they do, by a time limit or for good, and check that the others go on as if nothing had happened.
"
Class {
	#name : 'DsStopTest',
	#superclass : 'TestCase',
	#instVars : [
		'socket',
		'connection'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'running' }
DsStopTest >> setUp [

	super setUp.
	socket := DsSlowSocket new.
	connection := DsConnection new
		              setInput: socket output: socket;
		              yourself
]

{ #category : 'tests - futures' }
DsStopTest >> testActionsOfAFutureRunWhenWhoeverEndsItIsStopped [

	| future leave hasRun |
	future := DsFuture new.
	leave := Semaphore new.
	hasRun := Semaphore new.
	future
		whenDone: [ :ended | leave wait ];
		whenDone: [ :ended | hasRun signal ].
	[ future cancel ] valueWithin: 10 milliSeconds onTimeout: [ ].
	leave signal.
	self deny: (hasRun waitTimeoutSeconds: 5)
]

{ #category : 'tests - futures' }
DsStopTest >> testAllWhoWaitForAFutureWakeWhenOneIsStopped [
	"The first one is awake, but has not run yet."

	| future first hasEnded |
	future := DsFuture new.
	hasEnded := Semaphore new.
	first := [ future wait ] forkAt: Processor activePriority - 1.
	10 milliSeconds wait.
	[
		future wait.
		hasEnded signal ] forkAt: Processor activePriority - 1.
	10 milliSeconds wait.
	future fail: DsCancelled new.
	first terminate.
	self deny: (hasEnded waitTimeoutSeconds: 5).
	self assert: (future waitAtMost: 1 second)
]

{ #category : 'tests - futures' }
DsStopTest >> testBackgroundBlockThatEndsItsProcessHasAnEnd [

	| future |
	future := DsBackground new
		          start: [ Processor activeProcess terminate ] priority: Processor activePriority;
		          yourself.
	self assert: (future waitAtMost: 5 seconds).
	self assert: future error class equals: DsCancelled
]

{ #category : 'tests - connections' }
DsStopTest >> testMessageIsSentAsAWholeWhenItsSenderIsStopped [

	socket take: 3.
	[ connection send: #result id: 1 bytes: (ByteArray new: 100) ] valueWithin: 10 milliSeconds onTimeout: [ ].
	socket takeAll.
	connection send: #beat id: 2.
	self assert: connection nextFrame bytes size equals: 100.
	self assert: connection nextFrame id equals: 2
]

{ #category : 'tests - connections' }
DsStopTest >> testMessagesAreNotMixedWhenAWaitingSenderIsStopped [
	"The one that was stopped sends nothing."

	socket take: 3.
	[ connection send: #result id: 1 bytes: (ByteArray new: 100) ] forkAt: Processor activePriority + 1.
	[ connection send: #beat id: 2 ] valueWithin: 10 milliSeconds onTimeout: [ ].
	[ connection send: #beat id: 3 ] forkAt: Processor activePriority + 1.
	socket takeAll.
	connection send: #beat id: 4.
	self assert: connection nextFrame bytes size equals: 100.
	self assert: connection nextFrame id equals: 3.
	self assert: connection nextFrame id equals: 4
]

{ #category : 'tests - locks' }
DsStopTest >> testOneProcessUsesOpenSSLAfterATimeLimit [

	| isInside hasMetAnother leave |
	isInside := hasMetAnother := false.
	leave := Semaphore new.
	[
		DsOpenSSL critical: [
				isInside := true.
				leave wait.
				isInside := false ] ] forkAt: Processor activePriority + 1.
	[ DsOpenSSL critical: [ ] ] valueWithin: 10 milliSeconds onTimeout: [ ].
	[ DsOpenSSL critical: [ hasMetAnother := isInside ] ] valueWithin: 10 milliSeconds onTimeout: [ ].
	leave signal.
	self deny: hasMetAnother.
	self deny: (DsOpenSSL critical: [ isInside ])
]
