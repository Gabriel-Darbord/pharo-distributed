"
I am the processes of a pool on Windows, as a job object: Windows itself knows which they are, with those that a task started.

	job := DsSystem current groupOf: aDirectory.
	job open.
	job processIds

No process can delete a file that another one has open. So when the image of the pool has died, one worker ends the others before it removes the directory, also those that hang. The first one to make a mutex is that one.

The job and the mutex have names, made from that of the directory. Each worker inherits the handle of the job, so that the name stays as long as one of them runs, and the next pool can end workers that all hang.

Windows could end the workers by itself when the image of the pool dies. Nobody would be left then to remove the files.
"
Class {
	#name : 'DsWindowsJob',
	#superclass : 'DsProcessGroup',
	#instVars : [
		'handle'
	],
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'accessing' }
DsWindowsJob >> address [
	"Answer nil before #open and after #close."

	^ handle ifNotNil: [ handle isOpen ifTrue: [ handle address ] ]
]

{ #category : 'operations' }
DsWindowsJob >> close [

	handle ifNotNil: [ handle close ]
]

{ #category : 'private' }
DsWindowsJob >> end: pid of: job [
	"Its files are closed when it has ended, and not before."

	| endAskAndWait |
	endAskAndWait := 16r101001.
	DsSystem current
		withProcess: pid
		access: endAskAndWait
		do: [ :process |
				(self is: process in: job) ifTrue: [
						DsSystem current end: process.
						self library waitFor: process milliseconds: 5000 ] ]
		ifNone: [ ]
]

{ #category : 'operations' }
DsWindowsJob >> endAbandoned [
	"The process that runs me is none of them."

	self withJob: [ :job | self endOthersOf: job ] ifNone: [  ]
]

{ #category : 'operations' }
DsWindowsJob >> endOthers [
	"A worker that joined from elsewhere has a directory of its own, and no job."

	^ self
		  withJob: [ :job |
				  self isFirst and: [
						  self endOthersOf: job.
						  true ] ]
		  ifNone: [ true ]
]

{ #category : 'private' }
DsWindowsJob >> endOthersOf: job [
	"Twice: one that ended first may have started another process meanwhile."

	2 timesRepeat: [ (self processIdsOf: job) do: [ :each | each = DsSystem current processId ifFalse: [ self end: each of: job ] ] ]
]

{ #category : 'private' }
DsWindowsJob >> is: process in: job [
	"The number may belong to another process by now."

	| answer |
	answer := ByteArray new: 4.
	self library is: process inJob: job into: answer.
	^ (answer unsignedLongAt: 1) ~= 0
]

{ #category : 'private' }
DsWindowsJob >> isFirst [
	"I never close the handle: the mutex goes when this process ends, and then another one may be the first."

	| isThere |
	isThere := 183.
	self library createMutex: (DsSystem current wide: self name , '-cleaner').
	^ self library lastError ~= isThere
]

{ #category : 'accessing' }
DsWindowsJob >> library [

	^ DsWindowsLibrary uniqueInstance
]

{ #category : 'accessing' }
DsWindowsJob >> name [
	"Nobody else can guess the name of the directory."

	^ 'Local\' , directory basename
]

{ #category : 'operations' }
DsWindowsJob >> open [
	"The 1 at 17 lets the processes that I start inherit the handle."

	| security address |
	security := ByteArray new: 24.
	security
		unsignedLongAt: 1 put: 24;
		unsignedLongAt: 17 put: 1.
	address := self library createJob: (DsSystem current wide: self name) security: security.
	address isNull ifTrue: [ DsSystem current signalLastError: 'Cannot make a job object' ].
	handle := DsWindowsHandle on: address owner: self
]

{ #category : 'accessing' }
DsWindowsJob >> processIds [

	^ self withJob: [ :job | self processIdsOf: job ] ifNone: [ #(  ) ]
]

{ #category : 'private' }
DsWindowsJob >> processIdsOf: job [
	"The answer begins with how many processes there are and how many of them follow."

	| processes buffer |
	processes := 3.
	buffer := ByteArray new: 8 + (1024 * 8).
	self library
		information: processes
		ofJob: job
		into: buffer
		size: buffer size.
	^ (1 to: (buffer unsignedLongAt: 5)) collect: [ :each | buffer unsignedLongLongAt: each * 8 + 1 ]
]

{ #category : 'private' }
DsWindowsJob >> withJob: aBlock ifNone: anotherBlock [

	| all job |
	all := 16r1F001F.
	job := self library openJob: (DsSystem current wide: self name) access: all.
	job isNull ifTrue: [ ^ anotherBlock value ].
	^ [ aBlock value: job ] ensure: [ self library closeHandle: job ]
]
