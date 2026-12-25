"
I test workers that join through the network, as those of other machines do. They run on this one, each with a storage of its own, so that all they read from each other goes through the network.

The real check with two machines is in `checks/machines`.
"
Class {
	#name : 'DsMachineTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool',
		'secret',
		'directory',
		'processes'
	],
	#category : 'Distributed-Tests-Machines',
	#package : 'Distributed-Tests',
	#tag : 'Machines'
}

{ #category : 'helpers' }
DsMachineTest >> assertSums: aCollection [

	| expected |
	expected := (0 to: 9) collect: [ :key | key -> ((1 to: 1000) select: [ :each | each \\ 10 = key ]) sum ].
	self assertCollection: aCollection asArray hasSameElements: expected
]

{ #category : 'accessing' }
DsMachineTest >> defaultTimeLimit [

	^ 90 seconds
]

{ #category : 'helpers' }
DsMachineTest >> joinUnprotected [

	| aSecret |
	aSecret := secret.
	^ self startImage: [ :port :storage |
			  DsWorker
				  joinUnprotected: '127.0.0.1'
				  port: port
				  secret: aSecret
				  in: storage
				  dataPort: 0 ]
]

{ #category : 'helpers' }
DsMachineTest >> joinWith: aSecret after: aBlock [
	"It tells its code, as an image that is no copy."

	^ self startImage: [ :port :storage |
			  aBlock value.
			  DsWorker
				  join: '127.0.0.1'
				  port: port
				  secret: aSecret
				  in: storage
				  dataPort: 0 ]
]

{ #category : 'helpers' }
DsMachineTest >> restartUnprotected [

	pool stop.
	pool
		listenUnprotectedOn: #[ 127 0 0 1 ] port: 0 secret: secret;
		start
]

{ #category : 'running' }
DsMachineTest >> setUp [

	super setUp.
	secret := DsHandshake newSecret.
	processes := OrderedCollection new.
	directory := DsPoolDirectory create.
	pool := DsPool new
		        workerCount: 0;
		        memoryLimit: 512 * 1024 * 1024;
		        listenOn: #[ 127 0 0 1 ] port: 0 secret: secret;
		        start;
		        yourself
]

{ #category : 'helpers' }
DsMachineTest >> startImage: aBlock [
	"Start a copy of this image that evaluates the block with the port of the pool and a directory."

	| port image storage |
	port := pool joinPort.
	storage := directory.
	image := directory / ('worker-{1}.image' format: { processes size }).
	(DsImageCopy to: image onStart: [ aBlock value: port value: storage ]) write.
	^ processes add: (DsProcess
			   startImage: image
			   memory: 512 * 1024 * 1024
			   arguments: #( 'worker' )
			   log: directory / (image basename , '.log'))
]

{ #category : 'helpers' }
DsMachineTest >> startWorkers: count [

	count timesRepeat: [ self joinWith: secret after: [ ] ].
	pool waitForWorkers: count within: 60 seconds
]

{ #category : 'helpers' }
DsMachineTest >> sumsByKey [

	^ ((pool partition: (1 to: 1000) into: 6) collect: [ :each | each \\ 10 -> each ]) reduceByKey: [ :a :b | a + b ]
]

{ #category : 'running' }
DsMachineTest >> tearDown [

	pool ifNotNil: [ pool stop ].
	processes do: [ :each | each kill ].
	DsSystem current insist: [ directory ensureDeleteAll ].
	super tearDown
]

{ #category : 'tests' }
DsMachineTest >> testExchangeThroughTheNetwork [

	self startWorkers: 2.
	self assert: (pool workers collect: [ :each | each storage ] as: Set) size equals: 2.
	self assertSums: self sumsByKey.
	self assert: ((pool partition: (1 to: 1000)) sorted: [ :a :b | a > b ]) asArray equals: (1000 to: 1 by: -1) asArray.
	self assertEmpty: pool lostWorkers
]

{ #category : 'tests' }
DsMachineTest >> testFilesGoWithTheJobAndTheWorker [

	self startWorkers: 2.
	self assertSums: self sumsByKey.
	self waitUntil: [
		directory directories allSatisfy: [ :each | each directories noneSatisfy: [ :job | job basename beginsWith: 'job-' ] ] ].
	pool stop.
	self waitUntil: [ directory directories noneSatisfy: [ :each | each basename beginsWith: 'pharo-distributed-' ] ].
	self waitUntil: [ processes noneSatisfy: [ :each | each isRunning ] ]
]

{ #category : 'tests' }
DsMachineTest >> testKeptPartitionsOfOtherMachines [
	"In memory and in files: each worker reads what the other one has, and what a lost one had is computed again."

	| busy inMemory inFiles |
	self startWorkers: 2.
	inMemory := self sumsByKey keep.
	self assertSums: inMemory.
	pool keptMemory: 0.
	inFiles := self sumsByKey keep.
	self assertSums: inFiles.
	self assert: inFiles kept diskBytes > 0.
	busy := pool submit: [ 1 hour wait ].
	self assertSums: inMemory.
	self assertSums: inFiles.
	self assert: inMemory kept uses equals: inMemory partitionCount.
	processes first kill.
	self waitUntil: [ pool lostWorkers size = 1 ].
	self assert: inMemory kept isComplete not & inFiles kept isComplete not.
	self joinWith: secret after: [ ].
	self assertSums: inMemory.
	self assertSums: inFiles.
	inMemory drop.
	inFiles drop.
	busy cancel.
	self waitUntil: [
		(directory directories flatCollect: [ :each | each directories select: [ :kept | kept basename beginsWith: 'kept-' ] ]) isEmpty ]
]

{ #category : 'tests' }
DsMachineTest >> testLocalAndOtherWorkersTogether [

	pool stop.
	pool
		workerCount: 1;
		start.
	self startWorkers: 1.
	pool waitForWorkers: 2 within: 30 seconds.
	3 timesRepeat: [ self assertSums: self sumsByKey ].
	pool workers do: [ :each | self assert: each taskCount > 0 ]
]

{ #category : 'tests' }
DsMachineTest >> testLostMachine [
	"What it had written is lost with it, and is done again. Only one task ends its worker: the one that has the key 0."

	| marks |
	self startWorkers: 2.
	marks := directory / 'marks'.
	self assertSums: (self sumsByKey collectPartitions: [ :all |
				 (marks exists not and: [ all anySatisfy: [ :each | each key = 0 ] ]) ifTrue: [
						 marks ensureCreateFile.
						 DsSystem current kill: DsSystem current processId ].
				 all ]).
	self assert: pool lostWorkers size equals: 1.
	self assert: pool jobs last stages first losses > 0
]

{ #category : 'tests' }
DsMachineTest >> testPackagesThatMayDiffer [

	pool comparedPackages: [ :name | name = 'Distributed' ].
	self joinWith: secret after: [ DsMachineTest compile: 'answer ^ 42' classified: 'generated' ].
	pool waitForWorkers: 1 within: 60 seconds.
	self assertSums: self sumsByKey
]

{ #category : 'tests' }
DsMachineTest >> testPlacesInTheInspector [
	"An address and a port have no order that every version of Pharo knows: the column sorts their text."

	| column workers |
	self startWorkers: 2.
	column := (pool inspectionWorkers: SpPresenter new) columns last.
	workers := pool workers asArray.
	workers do: [ :each | self assert: (column readObject: each) equals: 'this machine:' , each place second printString ].
	self assert: (workers sorted: column sortFunction) equals: (workers sorted: [ :a :b | a placeText <= b placeText ])
]

{ #category : 'tests' }
DsMachineTest >> testPoolDoesNotStartWithoutEncryption [
	"As where no OpenSSL is found."

	pool stop.
	self withoutOpenSSL: [
			self
				should: [ pool start ]
				raise: DsTlsFailure
				whoseDescriptionIncludes: 'no OpenSSL was found'
				description: 'It says why' ].
	self deny: pool isRunning.
	self waitUntil: [ directory directories isEmpty ]
]

{ #category : 'tests' }
DsMachineTest >> testPortCanBeUsedAgain [
	"At once, when workers were connected to it a moment ago."

	| port |
	port := pool joinPort.
	self startWorkers: 1.
	pool stop.
	pool := DsPool new
		        workerCount: 0;
		        listenOn: #[ 127 0 0 1 ] port: port secret: secret;
		        start;
		        yourself.
	self assert: pool joinPort equals: port
]

{ #category : 'tests' }
DsMachineTest >> testPortThatIsTaken [
	"Two pools on one port would share the workers by chance."

	| other |
	other := DsPool new.
	other
		workerCount: 0;
		listenOn: #[ 127 0 0 1 ] port: pool joinPort secret: secret.
	self
		should: [ other start ]
		raise: DsError
		whoseDescriptionIncludes: 'Cannot listen on port'
		description: 'It says which port'.
	self deny: other isRunning
]

{ #category : 'tests' }
DsMachineTest >> testSavedOfOtherMachines [
	"The files come to the pool, and the pool gives them: no worker of this machine is there to do it."

	| saved |
	self startWorkers: 2.
	saved := self sumsByKey saved.
	self assertSums: saved.
	processes do: [ :each | each kill ].
	self waitUntil: [ pool workers isEmpty ].
	self joinWith: secret after: [ ].
	self assertSums: saved.
	self assert: pool newestJob stages size equals: 1.
	saved drop.
	self assertEmpty: (pool directory directories select: [ :each | each basename beginsWith: 'kept-' ])
]

{ #category : 'tests' }
DsMachineTest >> testStopWhileATaskHasAFileOpen [
	"The worker removes what it wrote, also what the task was still writing."

	| file |
	self startWorkers: 1.
	file := pool workers anyOne storage asFileReference / 'open'.
	pool submit: [
			| stream |
			stream := file binaryWriteStream.
			1 hour wait.
			stream close ].
	self waitUntil: [ file exists ].
	pool stop.
	self waitUntil: [ processes noneSatisfy: [ :each | each isRunning ] ].
	self deny: file parent exists
]

{ #category : 'tests' }
DsMachineTest >> testUnprotectedOnBothSides [
	"For who asks for it by name."

	self restartUnprotected.
	2 timesRepeat: [ self joinUnprotected ].
	pool waitForWorkers: 2 within: 60 seconds.
	self assertSums: self sumsByKey
]

{ #category : 'tests' }
DsMachineTest >> testUnprotectedPoolIsRefused [

	| worker |
	self restartUnprotected.
	worker := self joinWith: secret after: [ ].
	self waitUntil: [ worker isRunning not ].
	self assertEmpty: pool workers.
	self assert: (worker logText includesSubstring: 'does not encrypt the connection as this side does')
]

{ #category : 'tests' }
DsMachineTest >> testUnprotectedWorkerIsRefused [

	| worker |
	worker := self joinUnprotected.
	self waitUntil: [ worker isRunning not ].
	self assertEmpty: pool workers.
	self denyEmpty: pool refusals.
	self assert: (worker logText includesSubstring: 'only one of them encrypts')
]

{ #category : 'tests' }
DsMachineTest >> testWorkerAcceptedWhileAnotherOneConnects [
	"A worker opens two connections, one after the other. One that has only the first is not in the way of the others, and nobody can read from it."

	pool joinHandshake join: (DsConnection to: #[ 127 0 0 1 ] port: pool joinPort timeout: 10) as: 'receive' name: 'half'.
	self waitUntil: [ pool workers size = 1 ].
	self assert: pool workers anyOne placeText isNil.
	self startWorkers: 1.
	self assertSums: self sumsByKey.
	self assertEmpty: pool lostWorkers
]

{ #category : 'tests' }
DsMachineTest >> testWorkerWithOtherCode [

	| worker |
	worker := self joinWith: secret after: [ DsMachineTest compile: 'answer ^ 42' classified: 'generated' ].
	self waitUntil: [ worker isRunning not ].
	self assertEmpty: pool workers.
	self assert: (pool lostWorkers first includesSubstring: 'These packages differ: Distributed-Tests').
	self assert: (worker logText includesSubstring: 'These packages differ: Distributed-Tests')
]

{ #category : 'tests' }
DsMachineTest >> testWorkerWithoutTheSecret [

	| worker |
	worker := self joinWith: DsHandshake newSecret after: [ ].
	self waitUntil: [ worker isRunning not ].
	self assertEmpty: pool workers.
	self assert: (pool refusals first includesSubstring: 'does not know the secret').
	self assert: (worker logText includesSubstring: 'DsRefused')
]

{ #category : 'helpers' }
DsMachineTest >> waitUntil: aBlock [

	| end |
	end := Time millisecondClockValue + 60000.
	[ aBlock value ] whileFalse: [
			self assert: Time millisecondClockValue < end description: 'It took too long'.
			20 milliSeconds wait ]
]

{ #category : 'helpers' }
DsMachineTest >> withoutOpenSSL: aBlock [

	| versions |
	versions := DsOpenSSL class >> #versions.
	DsOpenSSL class compile: 'versions ^ #( ''0'' )' classified: 'generated'.
	DsOpenSSL forgetSession.
	aBlock ensure: [
			DsOpenSSL class addSelectorSilently: #versions withMethod: versions.
			DsOpenSSL forgetSession ]
]
