"
I am signalled when HDFS refuses something. I give the text of its error and the name of its Java class.

	[ (DsHdfs at: 'http://localhost:9870') / 'none' / 'here' ] on: DsHdfsError do: [ :error | error remoteClassName ]
"
Class {
	#name : 'DsHdfsError',
	#superclass : 'DsError',
	#instVars : [
		'remoteClassName'
	],
	#category : 'Distributed-Hadoop-Files',
	#package : 'Distributed-Hadoop',
	#tag : 'Files'
}

{ #category : 'instance creation' }
DsHdfsError class >> signalFrom: anHttpClient [
	"HDFS describes its errors in JSON, sometimes with the stack of Java after the first line. What stands in front of it may answer something else."

	| description |
	description := [ (STONJSON fromString: anHttpClient contents asString) at: 'RemoteException' ]
		               on: Error
		               do: [ Dictionary with: 'message' -> anHttpClient response statusLine printString with: 'exception' -> 'HTTP' ].
	^ self new
		  setRemoteClassName: (description at: 'exception');
		  signal: ((description at: 'message') copyUpTo: Character lf)
]

{ #category : 'testing' }
DsHdfsError >> isFileNotFound [

	^ remoteClassName = 'FileNotFoundException'
]

{ #category : 'accessing' }
DsHdfsError >> remoteClassName [
	"The name of the Java class of the error, or nil when HDFS gave no reason."

	^ remoteClassName
]

{ #category : 'initialization' }
DsHdfsError >> setRemoteClassName: aString [

	remoteClassName := aString
]
