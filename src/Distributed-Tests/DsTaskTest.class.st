"
I test what a task may be, what it answers, and how it fails, on a pool that all my tests share.
"
Class {
	#name : 'DsTaskTest',
	#superclass : 'TestCase',
	#instVars : [
		'counter'
	],
	#category : 'Distributed-Tests-Pool',
	#package : 'Distributed-Tests',
	#tag : 'Pool'
}

{ #category : 'accessing' }
DsTaskTest class >> resources [

	^ { DsPoolResource }
]

{ #category : 'helpers' }
DsTaskTest >> errorOf: aFuture [

	self assert: (aFuture waitAtMost: 20 seconds).
	^ aFuture error
]

{ #category : 'helpers' }
DsTaskTest >> pool [

	^ DsPoolResource current pool
]

{ #category : 'tests - refused' }
DsTaskTest >> shouldRefuse: aBlock because: aText [

	self
		should: [ self pool submit: aBlock ]
		raise: DsNotSendable
		whoseDescriptionIncludes: aText
		description: 'It was not refused'
]

{ #category : 'tests - refused' }
DsTaskTest >> testAssignmentToAnOuterVariableIsRefused [

	| total |
	total := 0.
	self shouldRefuse: [ total := total + 1 ] because: 'assigns total'.
	self assert: total equals: 0
]

{ #category : 'tests - refused' }
DsTaskTest >> testAssignmentToAnOwnVariableIsAllowed [

	self
		assert: (self valueOf: (self pool submit: [
						  | sum |
						  sum := 0.
						  #( 1 2 3 ) do: [ :each |
								  | double |
								  double := each * 2.
								  sum := sum + double ].
						  sum ]))
		equals: 12
]

{ #category : 'tests - refused' }
DsTaskTest >> testBlockInsideAnArgumentIsChecked [

	| inner |
	inner := [ self class ].
	self shouldRefuse: [ inner value ] because: 'uses self'.
	self should: [ self pool submit: #first with: { inner } ] raise: DsNotSendable
]

{ #category : 'tests - values' }
DsTaskTest >> testBlockWithArguments [

	self assert: (self valueOf: (self pool submit: [ :a :b | a - b ] withArguments: #( 5 3 ))) equals: 2
]

{ #category : 'tests - values' }
DsTaskTest >> testBlockWithoutArguments [

	self assert: (self valueOf: (self pool submit: [ 3 + 4 ])) equals: 7
]

{ #category : 'tests - limits' }
DsTaskTest >> testCancelRunning [

	| future |
	future := self pool submit: [ 1 hour wait ].
	self should: [ future valueWithin: 200 milliSeconds ] raise: DsTimeLimitExceeded.
	future cancel.
	self should: [ future value ] raise: DsCancelled.
	self assert: (self valueOf: (self pool submit: [ 1 ])) equals: 1
]

{ #category : 'tests - limits' }
DsTaskTest >> testCancelWaiting [

	| busy waiting |
	busy := (1 to: 2) collect: [ :each | self pool submit: [ 300 milliSeconds wait ] ].
	waiting := self pool submit: [ 5 ].
	waiting cancel.
	self assert: (self errorOf: waiting) class equals: DsCancelled.
	busy do: [ :each | self valueOf: each ]
]

{ #category : 'tests - errors' }
DsTaskTest >> testErrorComesBack [

	| error |
	error := self errorOf: (self pool submit: [ :number | 10 / number ] with: 0).
	self assert: error class equals: DsRemoteError.
	self assert: error remoteClassName equals: 'ZeroDivide'.
	self assert: (error remoteStack includesSubstring: 'SmallInteger>>/').
	self assert: (error remoteStack includesSubstring: 'testErrorComesBack').
	self deny: (error remoteStack includesSubstring: 'DsWorker')
]

{ #category : 'tests - errors' }
DsTaskTest >> testErrorInAProcessOfTheTask [

	| error |
	error := self errorOf: (self pool submit: [
				          [ nil bar ] fork.
				          10 seconds wait ]).
	self assert: error remoteClassName equals: 'MessageNotUnderstood'
]

{ #category : 'tests - errors' }
DsTaskTest >> testErrorIsSignaledByValue [

	self
		should: [ self valueOf: (self pool submit: [ nil foo ]) ]
		raise: DsRemoteError
		whoseDescriptionIncludes: 'foo'
		description: 'No error'
]

{ #category : 'tests - errors' }
DsTaskTest >> testErrorThatTheTaskHandles [

	self
		assert: (self valueOf: (self pool submit: [
						  [ 1 / 0 ]
							  on: ZeroDivide
							  do: [ :error | error return: 5 ] ]))
		equals: 5
]

{ #category : 'tests - errors' }
DsTaskTest >> testHaltIsAnError [

	self assert: (self errorOf: (self pool submit: [ Halt now ])) remoteClassName equals: 'Halt'
]

{ #category : 'tests - refused' }
DsTaskTest >> testInstanceVariableIsRefused [

	self shouldRefuse: [ counter ] because: 'uses the instance variable counter'
]

{ #category : 'tests - values' }
DsTaskTest >> testLargeValue [

	| bytes |
	bytes := ByteArray new: 20000000 withAll: 7.
	self assert: (self valueOf: (self pool submit: [ :each | each ] with: bytes)) equals: bytes
]

{ #category : 'tests - values' }
DsTaskTest >> testManyTasks [

	| futures |
	futures := (1 to: 500) collect: [ :each | self pool submit: [ :number | number * 2 ] with: each ].
	self assert: (futures collect: [ :each | self valueOf: each ]) equals: ((1 to: 500) collect: [ :each | each * 2 ])
]

{ #category : 'tests - values' }
DsTaskTest >> testMessage [

	self assert: (self valueOf: (self pool submit: (MessageSend receiver: 10 selector: #factorial))) equals: 10 factorial
]

{ #category : 'tests - errors' }
DsTaskTest >> testNotificationThatNobodyHandlesIsNoError [

	self
		assert: (self valueOf: (self pool submit: [
						  Notification signal.
						  3 ]))
		equals: 3
]

{ #category : 'tests - limits' }
DsTaskTest >> testOneTaskAtATimeInAWorker [
	"No more tasks leave than there are workers."

	| futures |
	futures := (1 to: 10) collect: [ :each | self pool submit: [ 20 milliSeconds wait ] ].
	[ futures allSatisfy: [ :each | each isDone ] ] whileFalse: [
			self assert: (self pool workers count: [ :each | each state = #busy ]) <= 2.
			5 milliSeconds wait ]
]

{ #category : 'tests - refused' }
DsTaskTest >> testOpenFileIsRefused [

	| file stream |
	file := FileLocator temp / 'distributed-open-file.txt'.
	stream := file binaryWriteStream.
	[ self shouldRefuse: [ stream nextPut: 1 ] because: 'a file this image has open' ] ensure: [
			stream close.
			file ensureDelete ]
]

{ #category : 'tests - refused' }
DsTaskTest >> testPoolIsRefused [

	| pool |
	pool := self pool.
	self shouldRefuse: [ pool submit: [ 1 ] ] because: 'a pool of workers'
]

{ #category : 'tests - refused' }
DsTaskTest >> testReturnIsRefused [

	self shouldRefuse: [ ^ 3 ] because: 'returns from its method with ^'
]

{ #category : 'tests - values' }
DsTaskTest >> testSelector [

	self assert: (self valueOf: (self pool submit: #factorial with: 5)) equals: 120.
	self assert: (self valueOf: (self pool submit: #between:and: withArguments: #( 2 1 3 )))
]

{ #category : 'tests - refused' }
DsTaskTest >> testSelfIsRefused [

	self shouldRefuse: [ self class ] because: 'uses self'
]

{ #category : 'tests - refused' }
DsTaskTest >> testSemaphoreIsRefused [

	| semaphore |
	semaphore := Semaphore new.
	self shouldRefuse: [ semaphore signal ] because: 'a semaphore'
]

{ #category : 'tests - errors' }
DsTaskTest >> testTaskThatEndsItsProcess [

	self assert:
		((self errorOf: (self pool submit: [ Processor activeProcess terminate ])) messageText includesSubstring: 'ended its process')
]

{ #category : 'tests - refused' }
DsTaskTest >> testThisContextIsRefused [

	self shouldRefuse: [ thisContext ] because: 'uses thisContext'
]

{ #category : 'tests - limits' }
DsTaskTest >> testTimeLimit [

	| task |
	task := DsTask work: (DsCall function: [ 1 hour wait ] arguments: #(  )).
	task timeLimit: 200 milliSeconds.
	self assert: (self errorOf: (self pool submitTask: task)) class equals: DsTimeLimitExceeded.
	self assert: (self valueOf: (self pool submit: [ 1 ])) equals: 1
]

{ #category : 'tests - limits' }
DsTaskTest >> testTimeLimitOfATaskThatNeverWaits [

	| task |
	task := DsTask work: (DsCall function: [ [ true ] whileTrue: [ Object new ] ] arguments: #(  )).
	task timeLimit: 200 milliSeconds.
	self assert: (self errorOf: (self pool submitTask: task)) class equals: DsTimeLimitExceeded.
	self assert: (self valueOf: (self pool submit: [ 1 ])) equals: 1
]

{ #category : 'tests - values' }
DsTaskTest >> testValueIsReadOnce [

	| future |
	future := self pool submit: [ OrderedCollection new ].
	self assert: (self valueOf: future) identicalTo: future value
]

{ #category : 'tests - errors' }
DsTaskTest >> testValueThatCannotBeSentIsAnError [

	self assert: (self errorOf: (self pool submit: [ Semaphore new ])) remoteClassName equals: 'DsNotSendable'
]

{ #category : 'tests - limits' }
DsTaskTest >> testValueWithin [

	| future |
	future := self pool submit: [ 10 seconds wait ].
	self should: [ future valueWithin: 50 milliSeconds ] raise: DsTimeLimitExceeded.
	self deny: future isDone.
	future cancel
]

{ #category : 'tests - values' }
DsTaskTest >> testValuesArriveInAnyOrder [
	"The slow task ends only when it sees the file that is written after the quick one."

	| signal slow quick |
	signal := FileLocator temp asFileReference / ('distributed-' , UUID new asString).
	slow := self pool
		        submit: [ :file |
				        [ file exists ] whileFalse: [ 10 milliSeconds wait ].
				        #slow ]
		        with: signal.
	[
		quick := self pool submit: [ #quick ].
		self assert: (self valueOf: quick) equals: #quick.
		self deny: slow isDone.
		signal ensureCreateFile.
		self assert: (self valueOf: slow) equals: #slow ] ensure: [
			slow cancel.
			signal ensureDelete ]
]

{ #category : 'tests - values' }
DsTaskTest >> testVariablesAreReadWhenTheTaskIsSubmitted [

	| number future |
	number := 1.
	future := self pool submit: [ number ].
	number := 2.
	self assert: (self valueOf: future) equals: 1
]

{ #category : 'tests - limits' }
DsTaskTest >> testWhenDone [

	| ended future |
	ended := Semaphore new.
	future := self pool submit: [ 1 ].
	future whenDone: [ :each | ended signal ].
	self deny: (ended waitTimeoutSeconds: 10).
	future whenDone: [ :each | ended signal ].
	self deny: (ended waitTimeoutSeconds: 1)
]

{ #category : 'tests - values' }
DsTaskTest >> testWorkersAreOtherProcesses [
	"Processes of two machines may have the same number."

	| who |
	who := [
		       {
			       NetNameResolver localHostName.
			       DsLibC uniqueInstance processId } ].
	self deny: (self valueOf: (self pool submit: who)) equals: who value
]

{ #category : 'helpers' }
DsTaskTest >> valueOf: aFuture [
	"A test must end, also when what it tests does not."

	^ aFuture valueWithin: 20 seconds
]
