"
I make the directory where a pool and its workers write, and remove those that nobody uses any more.

	directory := DsPoolDirectory create

Only the user of this image can enter it. Its name has the number of the process that made it: when that process does not run any more, the next pool on this machine removes the directory. That happens only when the image and all its workers were killed at once.
"
Class {
	#name : 'DsPoolDirectory',
	#superclass : 'Object',
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'cleaning' }
DsPoolDirectory class >> abandoned [
	"The directories whose process has ended."

	^ self parent directories select: [ :each |
			  (each basename beginsWith: self prefix) and: [
					  | number |
					  number := ((each basename allButFirst: self prefix size) copyUpTo: $-) asInteger.
					  number isNotNil and: [ (DsLibC uniqueInstance isRunning: number) not ] ] ]
]

{ #category : 'creating' }
DsPoolDirectory class >> create [

	| directory |
	self removeAbandoned.
	directory := self parent / ('{1}{2}-{3}' format: {
			              self prefix.
			              DsLibC uniqueInstance processId.
			              (DsHandshake randomBytes: 6) hex }).
	directory createDirectory.
	DsLibC uniqueInstance makePrivate: directory.
	^ directory
]

{ #category : 'accessing' }
DsPoolDirectory class >> parent [

	^ FileLocator temp asFileReference
]

{ #category : 'accessing' }
DsPoolDirectory class >> prefix [

	^ 'pharo-distributed-'
]

{ #category : 'cleaning' }
DsPoolDirectory class >> removeAbandoned [

	self abandoned do: [ :each |
			[ each ensureDeleteAll ]
				on: FileSystemError
				do: [ :error | "It is of another user, who will remove it" ] ]
]
