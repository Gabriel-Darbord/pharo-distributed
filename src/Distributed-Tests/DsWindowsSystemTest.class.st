"
I test what only Windows does in its own way: a number of a process that is given again soon, files that nobody can delete while they are open, and the job object that knows the workers of a pool. On another system there is nothing of this to test, and I have no tests there.
"
Class {
	#name : 'DsWindowsSystemTest',
	#superclass : 'DsSystemTest',
	#category : 'Distributed-Tests-System',
	#package : 'Distributed-Tests',
	#tag : 'System'
}

{ #category : 'testing' }
DsWindowsSystemTest class >> isAbstract [
	"Then the test runner leaves me out."

	^ (DsSystem current isKindOf: DsWindowsSystem) not
]

{ #category : 'testing' }
DsWindowsSystemTest class >> shouldInheritSelectors [

	^ false
]

{ #category : 'tests' }
DsWindowsSystemTest >> testInsistWaitsForAnOpenFile [

	| file stream |
	file := directory / 'open'.
	file writeStreamDo: [ :each | each nextPutAll: 'something' ].
	stream := file binaryReadStream.
	self should: [ file delete ] raise: CannotDeleteFileException.
	[
		200 milliSeconds wait.
		stream close ] fork.
	system insist: [ file delete ].
	self deny: file exists
]

{ #category : 'tests' }
DsWindowsSystemTest >> testJobKnowsItsProcesses [
	"Windows may start a console for the process. The job has it too."

	| job process |
	job := system groupOf: directory.
	self assertEmpty: job processIds.
	job open.
	process := DsProcess
		           startImage: (DsImageCopy to: directory / 'copy.image' onStart: [ 1 hour wait ]) write
		           memory: 512 * 1024 * 1024
		           arguments: #(  )
		           log: directory / 'copy.log'
		           group: job.
	self assertCollection: job processIds includesAll: { process pid }.
	job close.
	self assertCollection: job processIds includesAll: { process pid }.
	job endAbandoned.
	self deny: process isRunning.
	self assertEmpty: job processIds
]

{ #category : 'tests' }
DsWindowsSystemTest >> testLogCanGoWhileItIsWritten [

	self start: [ 1 hour wait ] during: [ :process |
			self assert: process isRunning.
			process log delete.
			self deny: process log exists ]
]

{ #category : 'tests' }
DsWindowsSystemTest >> testLongPathOfFiles [
	"Only an image needs a short path."

	| long pool |
	long := directory / (String new: 100 withAll: $a) / (String new: 100 withAll: $b) / (String new: 100 withAll: $c).
	pool := DsPool workers: 1.
	[
		(pool partition: #( 'one' 'two' )) writeLinesTo: long.
		self assert: (pool linesOf: long) asArray sorted equals: #( 'one' 'two' ) ] ensure: [ pool stop ]
]

{ #category : 'tests' }
DsWindowsSystemTest >> testNextPoolEndsWorkersThatAllHang [

	self withKilledPoolSuspending: [ :pids | pids ] do: [ :pids :poolDirectory |
			pids do: [ :each | self assert: (system isRunning: each) ].
			self waitUntil: [ DsPoolDirectory isAbandoned: poolDirectory ].
			DsPoolDirectory removeAbandonedIn: poolDirectory parent.
			pids do: [ :each | self deny: (system isRunning: each) ].
			self deny: poolDirectory exists ]
]

{ #category : 'tests' }
DsWindowsSystemTest >> testNumberOfAProcessThatEndedBefore [
	"The process that has the number now started after that time."

	self start: [ 1 hour wait ] during: [ :process |
			self assert: (system isRunning: process pid since: DateAndTime now).
			self deny: (system isRunning: process pid since: DateAndTime now - 1 hour) ]
]

{ #category : 'tests' }
DsWindowsSystemTest >> testPathTooLongForAnImage [
	"The virtual machine would write no image, and say nothing."

	| long pool |
	long := directory / (String new: 100 withAll: $a) / (String new: 100 withAll: $b).
	pool := DsPool new.
	pool storageIn: long.
	self
		should: [ pool start ]
		raise: DsError
		whoseDescriptionIncludes: 'too long for an image'
		description: 'It says what is wrong'.
	self assertEmpty: long children
]

{ #category : 'tests' }
DsWindowsSystemTest >> testPortTakenOnAnotherAddress [
	"Windows would let both listen when one of them does so on all addresses. The one with the single address would then get the connections to it."

	| all one another |
	all := #[ 0 0 0 0 ].
	one := #[ 127 0 0 1 ].
	another := #[ 127 0 0 2 ].
	{
		(all -> one).
		(one -> all).
		(all -> all).
		(one -> one) } do: [ :each |
		self withListenerOn: each key do: [ :port | self deny: (system isFree: port on: each value) description: each printString ] ].
	self withListenerOn: one do: [ :port | self assert: (system isFree: port on: another) ]
]

{ #category : 'tests' }
DsWindowsSystemTest >> testVirtualMachineOfAWorkerLeavesNoLog [
	"That of Pharo 13 writes one at each start, in the directory for temporary files. The one of this image may have some of other processes, whose numbers Windows gives again: so the pool gets a directory without any."

	OSEnvironment current setEnv: 'TMP' value: directory fullName during: [
			DsPool workers: 2 do: [ :pool |
					self assert: pool directory parent equals: directory.
					pool waitForWorkers: 2 within: 30 seconds ] ].
	self assertEmpty: (directory files select: [ :each | each basename beginsWith: 'pharo-' ])
]

{ #category : 'tests' }
DsWindowsSystemTest >> testWorkerEndsTheOneThatHangs [
	"Nobody could remove the files that it has open."

	self withKilledPoolSuspending: [ :pids | { pids first } ] do: [ :pids :poolDirectory |
			self waitUntil: [ pids noneSatisfy: [ :each | system isRunning: each ] ].
			self deny: poolDirectory exists ]
]

{ #category : 'helpers' }
DsWindowsSystemTest >> withKilledPoolSuspending: aBlock do: anotherBlock [
	"Kill the image of a pool with two busy workers, after some of them were suspended: those that the first block answers. Give the numbers of the workers and the directory of the pool to the other block."

	| driver pids poolDirectory |
	driver := DsProcess
		          startImage: (DsImageCopy to: directory / 'driver.image' onStart: [ DsPoolTest driveIn: directory ]) write
		          memory: 512 * 1024 * 1024
		          arguments: #( 'driver' )
		          log: directory / 'driver.log'.
	[
		self waitUntil: [ (directory / 'pids') exists ].
		pids := (system insist: [ (directory / 'pids') contents ]) lines collect: [ :each | each asInteger ].
		poolDirectory := (directory / 'where') contents asFileReference.
		(aBlock value: pids) do: [ :each | system suspend: each ].
		driver kill.
		anotherBlock value: pids value: poolDirectory ] ensure: [
			driver kill.
			self waitUntil: [ driver isRunning not ] ]
]

{ #category : 'helpers' }
DsWindowsSystemTest >> withListenerOn: anAddress do: aBlock [
	"Give the block a port where somebody listens on this address."

	| socket |
	socket := Socket newTCP.
	^ [
		  socket listenOn: 0 backlogSize: 1 interface: anAddress.
		  aBlock value: socket localPort ] ensure: [ socket closeAndDestroy: 0 ]
]
